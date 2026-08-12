/**
 * Auth Guard — ตรวจสอบสถานะการเข้าสู่ระบบในหน้า static HTML
 * หากยังไม่ login จะ redirect ไป /login
 *
 * ต้องตั้งค่า window.__SUPABASE_URL__ และ window.__SUPABASE_ANON_KEY__
 * ก่อนเรียก script นี้ (ดูใน index.html)
 */
(function () {
  // ⚠️ ใส่ค่าจาก Supabase ของคุณที่นี่
  var SUPABASE_URL = "https://jmvszrvrkqnvexlfseen.supabase.co"
  var SUPABASE_ANON_KEY = "sb_publishable_fX48RTgmjtb2wTa2XjehXA_RulXZtIv"
  // ถ้ายังไม่ได้ตั้งค่า ให้ข้ามการตรวจสอบ (โหมด dev)
  if (SUPABASE_URL === "YOUR_SUPABASE_URL" || !SUPABASE_URL) {
    console.warn("[auth-guard] ยังไม่ได้ตั้งค่า Supabase URL/Key กรุณาแก้ไขใน auth-guard.js");
    return;
  }

  // หน้าที่ไม่ต้อง login
  var PUBLIC_PATHS = ["/login", "/login/student", "/login/teacher"];

  // ตรวจสอบ token ใน localStorage (Supabase เก็บ session ใน localStorage)
  var STORAGE_KEY = "sb-" + SUPABASE_URL.replace("https://", "").replace(".supabase.co", "") + "-auth-token";
  var session = null;

  try {
    var stored = localStorage.getItem(STORAGE_KEY);
    if (stored) {
      session = JSON.parse(stored);
    }
  } catch (e) {
    // อาจเป็น format อื่น ลองหา key ที่ขึ้นต้นด้วย sb-
    for (var i = 0; i < localStorage.length; i++) {
      var key = localStorage.key(i);
      if (key && key.indexOf("sb-") === 0 && key.indexOf("auth-token") !== -1) {
        try {
          session = JSON.parse(localStorage.getItem(key));
          break;
        } catch (e2) {}
      }
    }
  }

  var currentPath = window.location.pathname;
  var isPublicPath = PUBLIC_PATHS.some(function (p) {
    return currentPath === p || currentPath.indexOf(p + "/") === 0;
  });

  // ถ้าอยู่ในหน้า public ไม่ต้องตรวจสอบ
  if (isPublicPath) return;

  // ถ้าไม่มี session ให้ redirect ไป login
  if (!session || !session.access_token) {
    // เก็บ path ปัจจุบันไว้กลับมาหลัง login
    sessionStorage.setItem("auth_redirect", currentPath);
    window.location.href = "/login";
    return;
  }

  // ตรวจสอบ token หมดอายุ
  if (session.expires_at) {
    var now = Math.floor(Date.now() / 1000);
    if (now >= session.expires_at) {
      sessionStorage.setItem("auth_redirect", currentPath);
      window.location.href = "/login";
      return;
    }
  }

  // เก็บข้อมูล user ไว้ใช้ในหน้า
  window.__AUTH_USER__ = session.user || null;

  // ส่ง event บอกว่า auth พร้อมแล้ว
  window.dispatchEvent(new CustomEvent("auth-ready", { detail: { user: window.__AUTH_USER__ } }));
})();
