// Fichas ANS: aviso diário no celular.
// O agendamento do banco chama esta função toda hora (ver supabase/contas-e-avisos.sql).
// Ela avisa os celulares que escolheram aquela hora: fichas para cobrar hoje e, para a administração,
// as contas a pagar que vencem hoje ou já venceram.
import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

// data e hora de Brasília
function agoraBrasil() {
  const p = Object.fromEntries(new Intl.DateTimeFormat("en-CA", { timeZone: "America/Sao_Paulo", year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", hourCycle: "h23" })
    .formatToParts(new Date()).map(x => [x.type, x.value]));
  return { hoje: `${p.year}-${p.month}-${p.day}`, hora: Number(p.hour) };
}
const money = (c: number) => (c / 100).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });

// mesma conta da ficha no aplicativo: pagamentos quitam as parcelas mais antigas primeiro
type Cli = { proxima_visita: string | null; compras: any[]; pagamentos: any[] };
// compra arquivada (não vai mais receber): fica só o que já tinha sido pago dela
const efetiva = (v: any) => !v.arquivada ? v : { ...v, total: v.arquivada.pago || 0, parcelas: v.arquivada.pago ? [{ venc: (v.parcelas && v.parcelas[0] && v.parcelas[0].venc) || v.data, valor: v.arquivada.pago }] : [] };
function resumo(c0: Cli, hoje: string) {
  const c = { ...c0, compras: (c0.compras || []).map(efetiva) };
  const total = (c.compras || []).reduce((s, v) => s + (v.total || 0), 0);
  const pago = (c.pagamentos || []).reduce((s, p) => s + (p.valor || 0), 0);
  const saldo = Math.max(0, total - pago);
  // venda à vista: o pagamento ligado a ela quita só ela
  const ligados = new Set((c.pagamentos || []).filter(p => p.venda).map(p => p.venda));
  const pagas = new Set((c.compras || []).filter(v => v.avista && ligados.has(v.id)).map(v => v.id));
  const parcelas = (c.compras || []).filter(v => !pagas.has(v.id)).flatMap(v => (v.parcelas || []).map((p: any) => ({ venc: p.venc as string, valor: p.valor as number, vd: v.data as string })))
    .sort((a, b) => a.venc.localeCompare(b.venc) || String(a.vd).localeCompare(String(b.vd)));
  let resto = (c.pagamentos || []).filter(p => !(p.venda && pagas.has(p.venda))).reduce((s, p) => s + (p.valor || 0), 0);
  const abertas: { venc: string; falta: number }[] = [];
  for (const p of parcelas) { const pg = Math.min(resto, p.valor); resto -= pg; if (p.valor - pg > 0) abertas.push({ venc: p.venc, falta: p.valor - pg }); }
  const vencido = abertas.filter(p => p.venc <= hoje).reduce((s, p) => s + p.falta, 0);
  const visita = c.proxima_visita || (abertas[0] ? abertas[0].venc : null);
  return { saldo, visita, cobrar: vencido || (abertas[0] ? abertas[0].falta : 0) };
}

async function fichasDoDia(loja: string, hoje: string) {
  const { data, error } = await sb.from("clientes").select("proxima_visita,compras,pagamentos").eq("owner", loja);
  if (error) throw error;
  let n = 0, atrasadas = 0, total = 0;
  for (const c of data || []) {
    const r = resumo(c as Cli, hoje);
    if (!r.visita) continue;
    if (r.visita === hoje || (r.visita < hoje && r.saldo > 0)) { n++; total += r.cobrar; if (r.visita < hoje) atrasadas++; }
  }
  return { n, atrasadas, total };
}

Deno.serve(async req => {
  const { data: cfg } = await sb.from("push_config").select("chave,valor");
  const C = Object.fromEntries((cfg || []).map(x => [x.chave, x.valor]));
  if (!C.segredo || req.headers.get("x-segredo") !== C.segredo) return new Response("não autorizado", { status: 401 });
  webpush.setVapidDetails("https://natalia-sousa297.github.io/fichas-ans/", C.vapid_publica, C.vapid_privada);

  const corpo = await req.json().catch(() => ({}));
  const { hoje, hora } = agoraBrasil();
  let q = sb.from("push_inscricoes").select("endpoint,user_id,p256dh,auth,hora");
  q = corpo.endpoint ? q.eq("endpoint", corpo.endpoint) : q.eq("hora", hora); // "endpoint": envio de teste para um celular
  const { data: insc, error } = await q;
  if (error) return new Response(error.message, { status: 500 });

  const cacheLoja = new Map<string, Awaited<ReturnType<typeof fichasDoDia>>>();
  const res: any[] = [];
  for (const s of insc || []) {
    try {
      const { data: p } = await sb.from("profiles").select("id,loja,status,is_admin").eq("id", s.user_id).maybeSingle();
      if (!p || p.status !== "ativo") { res.push({ pulou: "sem acesso" }); continue; }
      const loja = p.loja || p.id;
      if (p.loja) { const { data: d } = await sb.from("profiles").select("status").eq("id", p.loja).maybeSingle(); if (!d || d.status !== "ativo") { res.push({ pulou: "loja sem acesso" }); continue; } }
      if (!cacheLoja.has(loja)) cacheLoja.set(loja, await fichasDoDia(loja, hoje));
      const f = cacheLoja.get(loja)!;
      const partes: string[] = [];
      if (f.n) partes.push(`${f.n} ${f.n === 1 ? "ficha" : "fichas"} para cobrar${f.atrasadas ? ` (${f.atrasadas} ${f.atrasadas === 1 ? "atrasada" : "atrasadas"})` : ""}${p.loja ? "" : " · " + money(f.total)}`);
      if (p.is_admin && !p.loja) {
        const { data: cp } = await sb.from("contas_pagar").select("valor,vencimento").eq("owner", p.id).is("pago_em", null).lte("vencimento", hoje);
        if (cp && cp.length) {
          const atr = cp.filter(x => x.vencimento < hoje).length, tot = cp.reduce((a, x) => a + x.valor, 0);
          partes.push(`${cp.length} ${cp.length === 1 ? "conta a pagar" : "contas a pagar"}${atr ? ` (${atr} ${atr === 1 ? "vencida" : "vencidas"})` : ""} · ${money(tot)}`);
        }
      }
      if (!partes.length) { res.push({ pulou: "nada hoje" }); continue; }
      await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } },
        JSON.stringify({ title: "Fichas de hoje", body: partes.join("\n"), url: "./" }), { TTL: 6 * 3600, urgency: "normal" });
      res.push({ enviado: true });
    } catch (e: any) {
      const st = e && e.statusCode;
      if (st === 404 || st === 410) await sb.from("push_inscricoes").delete().eq("endpoint", s.endpoint); // celular desinscrito
      res.push({ erro: st || String(e && e.message || e) });
    }
  }
  return new Response(JSON.stringify({ hoje, hora, inscricoes: (insc || []).length, res }), { headers: { "Content-Type": "application/json" } });
});
