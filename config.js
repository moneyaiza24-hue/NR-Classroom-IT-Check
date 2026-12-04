// ===== ตั้งค่าการเชื่อมต่อฐานข้อมูล (Supabase) =====
// ค่าทั้งสองหาได้ที่ Supabase Dashboard → Project Settings → API
// ใช้ "anon public" key เท่านั้น (ปลอดภัยที่จะอยู่บน GitHub Pages เพราะความปลอดภัยคุมด้วย RLS ใน schema.sql)
// ห้ามใส่ service_role key เด็ดขาด
window.NR_CONFIG = {
  SUPABASE_URL: "https://moneyaiza24-hue.github.io/NR-Classroom-IT-Check/",
  SUPABASE_ANON_KEY: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImtqZW5hd3p2aHJuY21vZWRkcGN1Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYzNDUxMTgsImV4cCI6MjExMTkyMTExOH0.VuTU3hu4vk_nQti-JTFAb1QwGHb0NzO3iwPeh9XHlm4",
  // โดเมนอีเมลภายในที่ใช้แปลง "ชื่อผู้ใช้" → อีเมล (ไม่มีการส่งอีเมลจริง) ปกติไม่ต้องแก้
  EMAIL_DOMAIN: "nrcheck.app"
};
