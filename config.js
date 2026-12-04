// ===== ตั้งค่าการเชื่อมต่อฐานข้อมูล (Supabase) =====
// ค่าทั้งสองหาได้ที่ Supabase Dashboard → Project Settings → API
// ใช้ "anon public" key เท่านั้น (ปลอดภัยที่จะอยู่บน GitHub Pages เพราะความปลอดภัยคุมด้วย RLS ใน schema.sql)
// ห้ามใส่ service_role key เด็ดขาด
window.NR_CONFIG = {
  SUPABASE_URL: "https://YOUR_PROJECT_ID.supabase.co",
  SUPABASE_ANON_KEY: "YOUR_ANON_PUBLIC_KEY",
  // โดเมนอีเมลภายในที่ใช้แปลง "ชื่อผู้ใช้" → อีเมล (ไม่มีการส่งอีเมลจริง) ปกติไม่ต้องแก้
  EMAIL_DOMAIN: "nrcheck.app"
};
