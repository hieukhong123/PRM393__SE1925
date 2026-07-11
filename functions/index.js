/**
 * Cloud Functions cho NovaMusic — xử lý gửi OTP qua email và xác thực.
 *
 * Deploy: từ thư mục functions/  ->  firebase deploy --only functions
 *
 * Cần cấu hình biến môi trường cho email gửi đi (xem FIREBASE_SETUP_GUIDE.md):
 *   firebase functions:config:set gmail.user="you@gmail.com" gmail.pass="app-password"
 * (hoặc dùng SendGrid / Resend — chỉ cần đổi phần transporter bên dưới)
 */

const functions = require("firebase-functions");
const admin = require("firebase-admin");
const nodemailer = require("nodemailer");

admin.initializeApp();
const db = admin.firestore();

const REGION = "asia-southeast1";
const OTP_TTL_MINUTES = 5;
const OTP_COLLECTION = "otp_codes"; // doc id = email

// ---------------------------------------------------------------------
// Cấu hình transporter gửi mail (Gmail SMTP làm ví dụ)
// ---------------------------------------------------------------------
function buildTransporter() {
  const gmailUser = functions.config().gmail?.user;
  const gmailPass = functions.config().gmail?.pass;

  return nodemailer.createTransport({
    service: "gmail",
    auth: { user: gmailUser, pass: gmailPass },
  });
}

function generateOtp() {
  return Math.floor(100000 + Math.random() * 900000).toString(); // 6 số
}

async function sendOtpEmail(email, otp, purpose) {
  const transporter = buildTransporter();
  const subject =
    purpose === "reset"
      ? "NovaMusic - Mã OTP đặt lại mật khẩu"
      : "NovaMusic - Mã xác nhận đăng ký";

  await transporter.sendMail({
    from: '"NovaMusic" <no-reply@novamusic.app>',
    to: email,
    subject,
    html: `
      <div style="font-family:Arial,sans-serif;padding:24px;background:#121212;color:#fff;">
        <h2 style="color:#1ED760;">NovaMusic</h2>
        <p>Mã xác nhận của bạn là:</p>
        <p style="font-size:32px;font-weight:bold;letter-spacing:6px;">${otp}</p>
        <p>Mã có hiệu lực trong ${OTP_TTL_MINUTES} phút. Vui lòng không chia sẻ mã này cho bất kỳ ai.</p>
      </div>
    `,
  });
}

// ---------------------------------------------------------------------
// 1) Gửi OTP cho luồng ĐĂNG KÝ
// ---------------------------------------------------------------------
exports.sendRegistrationOtp = functions
  .region(REGION)
  .https.onCall(async (data) => {
    const email = (data.email || "").toLowerCase().trim();
    if (!email) {
      throw new functions.https.HttpsError("invalid-argument", "Thiếu email.");
    }

    // Không cho đăng ký trùng email đã tồn tại
    const existing = await admin
      .auth()
      .getUserByEmail(email)
      .catch(() => null);
    if (existing) {
      throw new functions.https.HttpsError("already-exists", "Email đã được đăng ký.");
    }

    const otp = generateOtp();
    const expiresAt = Date.now() + OTP_TTL_MINUTES * 60 * 1000;

    await db.collection(OTP_COLLECTION).doc(email).set({
      otp,
      purpose: "register",
      expiresAt,
      attempts: 0,
    });

    await sendOtpEmail(email, otp, "register");
    return { success: true };
  });

// ---------------------------------------------------------------------
// 2) Xác thực OTP + tạo tài khoản thật (Auth + Firestore profile)
// ---------------------------------------------------------------------
exports.verifyOtpAndRegister = functions
  .region(REGION)
  .https.onCall(async (data) => {
    const email = (data.email || "").toLowerCase().trim();
    const otp = (data.otp || "").trim();
    const username = (data.username || "").trim();
    const password = data.password || "";

    if (!email || !otp || !username || password.length < 6) {
      throw new functions.https.HttpsError("invalid-argument", "Thiếu hoặc sai dữ liệu.");
    }

    const otpRef = db.collection(OTP_COLLECTION).doc(email);
    const otpDoc = await otpRef.get();

    if (!otpDoc.exists) {
      throw new functions.https.HttpsError("not-found", "Không tìm thấy yêu cầu OTP.");
    }

    const otpData = otpDoc.data();
    if (otpData.expiresAt < Date.now()) {
      await otpRef.delete();
      throw new functions.https.HttpsError("deadline-exceeded", "Mã OTP đã hết hạn.");
    }
    if (otpData.attempts >= 5) {
      await otpRef.delete();
      throw new functions.https.HttpsError("resource-exhausted", "Quá số lần thử.");
    }
    if (otpData.otp !== otp) {
      await otpRef.update({ attempts: admin.firestore.FieldValue.increment(1) });
      throw new functions.https.HttpsError("invalid-argument", "Mã OTP không đúng.");
    }

    // OTP đúng -> tạo user Firebase Auth
    const userRecord = await admin.auth().createUser({
      email,
      password,
      displayName: username,
      emailVerified: true, // đã xác thực qua OTP nên đánh dấu luôn
    });

    // Lưu hồ sơ vào Firestore (collection "users")
    await db.collection("users").doc(userRecord.uid).set({
      uid: userRecord.uid,
      email,
      username,
      photoUrl: null,
      role: "user",
      createdAt: new Date().toISOString(),
    });

    await otpRef.delete();

    // Trả về custom token để client đăng nhập ngay, không cần login lại
    const customToken = await admin.auth().createCustomToken(userRecord.uid);
    return { customToken };
  });

// ---------------------------------------------------------------------
// 3) Gửi OTP cho luồng QUÊN MẬT KHẨU (UC-17)
// ---------------------------------------------------------------------
exports.sendResetPasswordOtp = functions
  .region(REGION)
  .https.onCall(async (data) => {
    const email = (data.email || "").toLowerCase().trim();
    if (!email) {
      throw new functions.https.HttpsError("invalid-argument", "Thiếu email.");
    }

    const user = await admin
      .auth()
      .getUserByEmail(email)
      .catch(() => null);
    if (!user) {
      throw new functions.https.HttpsError("not-found", "Email chưa được đăng ký.");
    }

    const otp = generateOtp();
    const expiresAt = Date.now() + OTP_TTL_MINUTES * 60 * 1000;

    await db.collection(OTP_COLLECTION).doc(email).set({
      otp,
      purpose: "reset",
      expiresAt,
      attempts: 0,
    });

    await sendOtpEmail(email, otp, "reset");
    return { success: true };
  });

// ---------------------------------------------------------------------
// 4) Xác thực OTP + đặt lại mật khẩu
// ---------------------------------------------------------------------
exports.resetPasswordWithOtp = functions
  .region(REGION)
  .https.onCall(async (data) => {
    const email = (data.email || "").toLowerCase().trim();
    const otp = (data.otp || "").trim();
    const newPassword = data.newPassword || "";

    if (!email || !otp || newPassword.length < 6) {
      throw new functions.https.HttpsError("invalid-argument", "Thiếu hoặc sai dữ liệu.");
    }

    const otpRef = db.collection(OTP_COLLECTION).doc(email);
    const otpDoc = await otpRef.get();

    if (!otpDoc.exists || otpDoc.data().purpose !== "reset") {
      throw new functions.https.HttpsError("not-found", "Không tìm thấy yêu cầu OTP.");
    }
    const otpData = otpDoc.data();
    if (otpData.expiresAt < Date.now()) {
      await otpRef.delete();
      throw new functions.https.HttpsError("deadline-exceeded", "Mã OTP đã hết hạn.");
    }
    if (otpData.otp !== otp) {
      await otpRef.update({ attempts: admin.firestore.FieldValue.increment(1) });
      throw new functions.https.HttpsError("invalid-argument", "Mã OTP không đúng.");
    }

    const user = await admin.auth().getUserByEmail(email);
    await admin.auth().updateUser(user.uid, { password: newPassword });
    await otpRef.delete();

    return { success: true };
  });
