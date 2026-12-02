// 心伴：實體打卡娃娃訂單通知信
// App 送出訂單後呼叫這個函式；它會把「這個帳號還沒寄出通知的訂單」逐張用 Resend 寄給負責人。
// 需要的設定（Supabase → Edge Functions → Secrets；名稱用底線或連字號都可以）：
//   RESEND_API_KEY   Resend 的 API 金鑰
//   DOLL_ORDER_TO    收件信箱（多個用逗號分隔；Resend 未驗證網域前只能寄到註冊 Resend 的信箱）
//   DOLL_ORDER_FROM  （選填）寄件人，預設「心伴訂單 <onboarding@resend.dev>」
import { createClient } from "npm:@supabase/supabase-js@2.89.0";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
const esc = (s: unknown) =>
  String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
const tw = (t: string | null) =>
  t ? new Date(t).toLocaleString("zh-TW", { timeZone: "Asia/Taipei", hour12: false }) : "—";
const STEMS = ["庚", "辛", "壬", "癸", "甲", "乙", "丙", "丁", "戊", "己"];
const TAP = "https://xlong928.github.io/Soul/sound-companion/#tap=";

function buildMail(rows: [string, string][]) {
  const html = `<div style="font-family:system-ui,-apple-system,'PingFang TC','Noto Sans TC',sans-serif;color:#2E3A48">
<h2 style="margin:0 0 8px">新的實體打卡娃娃訂單</h2>
<p style="margin:0 0 16px">請依下列資料製作娃娃，NFC 晶片寫入一筆「網址（URL）」紀錄，再寄給收件人。付款請另外與主人聯絡。</p>
<table style="border-collapse:collapse">${rows.map(([k, v]) =>
    `<tr><th style="text-align:left;padding:6px 12px 6px 0;vertical-align:top;white-space:nowrap">${esc(k)}</th><td style="padding:6px 0">${esc(v)}</td></tr>`).join("")}</table>
<p style="margin:16px 0 0;color:#5B6B7B;font-size:13px">寄出後請在 Supabase 後台的 doll_orders 表把 status 改成 shipped，並填 shipped_at、tracking。</p></div>`;
  const text = rows.map(([k, v]) => `${k}：${v}`).join("\n");
  return { html, text };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });
  const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "");
  const { data: who, error: whoErr } = await admin.auth.getUser(token);
  if (whoErr || !who?.user) return json({ error: "unauthorized" }, 401);
  const user = who.user;

  // 名稱用底線或連字號都可以（例：RESEND_API_KEY 或 RESEND-API-KEY）
  const env = (n: string) => Deno.env.get(n) || Deno.env.get(n.replaceAll("_", "-"));
  const key = env("RESEND_API_KEY"), to = env("DOLL_ORDER_TO");
  if (!key || !to) return json({ sent: 0, pending: true, reason: "not_configured" });
  const from = env("DOLL_ORDER_FROM") || "心伴訂單 <onboarding@resend.dev>";
  // 從設定值裡找出 email（容許全形字、引號、mailto:、逗號／分號／空白分隔）
  const EMAIL = /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g;
  const toList = [...new Set(to.normalize("NFKC").match(EMAIL) || [])];
  if (!toList.length) {
    const swapped = /^\s*re_/.test(to) && /@/.test(key);
    console.error("DOLL_ORDER_TO has no valid email", { length: to.length, hasAt: to.includes("@"), swapped });
    return json({ sent: 0, reason: "bad_to", swapped, hasAt: to.normalize("NFKC").includes("@") });
  }
  if (!/^\s*re_/.test(key)) console.error("RESEND_API_KEY does not start with re_");
  const send = (subject: string, mail: { html: string; text: string }) =>
    fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: "Bearer " + key.trim(), "Content-Type": "application/json" },
      body: JSON.stringify({ from, to: toList, subject, html: mail.html, text: mail.text, ...(user.email ? { reply_to: user.email } : {}) }),
    });

  // ---- 寄出這個帳號還沒通知的訂單
  const { data: orders, error } = await admin.from("doll_orders").select("*")
    .eq("owner_id", user.id).is("notified_at", null).neq("status", "cancelled").order("id");
  if (error) return json({ error: error.message }, 500);

  let sent = 0;
  const failed: string[] = [];
  for (const o of orders || []) {
    // 先搶下這張訂單（同時呼叫兩次也只寄一封）
    const { data: claimed } = await admin.from("doll_orders").update({ notified_at: new Date().toISOString() })
      .eq("id", o.id).is("notified_at", null).select("id");
    if (!claimed?.length) continue;

    const { data: c } = await admin.from("companions")
      .select("id,name,egg_pattern,fate_stem,registered_at,born_at,species(name_zh,year)")
      .eq("id", o.companion_id).single();
    const sp = (c as any)?.species || {};
    const name = c?.name || "（未命名）";
    const rows: [string, string][] = [
      ["訂單編號", "#" + o.id],
      ["下單時間", tw(o.created_at)],
      ["心伴 ID", o.companion_id],
      ["種類", `${sp.name_zh || ""} ${sp.year || ""}`.trim()],
      ["名字", name],
      ["領取時間", tw(c?.registered_at ?? null)],
      ["出生時間", tw(c?.born_at ?? null)],
      ["蛋花紋", c?.egg_pattern != null ? String(c.egg_pattern) : "—"],
      ["命定天干", c?.fate_stem != null ? `${STEMS[c.fate_stem]}（${c.fate_stem}）` : "—"],
      ["NFC 寫入網址", TAP + o.companion_id],
      ["收件人", o.recipient],
      ["電話", o.phone],
      ["地址", o.address],
      ["備註", o.note || "—"],
      ["主人帳號", user.email || "—"],
    ];
    const r = await send(`心伴娃娃訂單 #${o.id}：${o.companion_id}（${name}）`, buildMail(rows));
    if (r.ok) sent++;
    else {
      failed.push(`#${o.id} ${r.status}`);
      console.error("resend failed", o.id, r.status, await r.text());
      await admin.from("doll_orders").update({ notified_at: null }).eq("id", o.id);
    }
  }
  return json({ sent, failed });
});
