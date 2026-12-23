using System.Net;

namespace Nabd.Application.Auth;

/// <summary>Branded bilingual HTML email templates matching NABD's visual identity (teal palette, Tajawal/Poppins, RTL/LTR).</summary>
internal static class EmailTemplates
{
    public const string LogoCid = "nabd-logo";

    public static string Code(string arTitle, string enTitle, string code)
    {
        var safeAr = WebUtility.HtmlEncode(arTitle);
        var safeEn = WebUtility.HtmlEncode(enTitle);
        var safeCode = WebUtility.HtmlEncode(code);

        var preheader = $"{safeAr}: {safeCode} · {safeEn}: {safeCode}";

        var content = $"""
            <!-- Arabic section -->
            <div dir="rtl" style="text-align:right;font-family:'Tajawal','Poppins',Arial,'Segoe UI',sans-serif;">
              <p style="margin:0 0 8px 0;font-size:13px;font-weight:500;color:#0B8FAC;letter-spacing:0.2px;">رمز التحقق الآمن</p>
              <h2 style="margin:0 0 10px 0;font-size:21px;font-weight:500;line-height:1.45;color:#222222;">{safeAr}</h2>
              <p style="margin:0 0 22px 0;font-size:14px;font-weight:400;line-height:1.8;color:#555555;">
                استخدم الرمز التالي لإتمام طلبك على منصة نبض. هذا الرمز مخصص لك فقط.
              </p>
            </div>

            <!-- OTP code card -->
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="margin:0 0 22px 0;">
              <tr>
                <td align="center" style="background-color:#EBF7F5;border:1.5px solid #7BC1B7;border-radius:14px;padding:24px 16px;">
                  <div dir="ltr" style="font-family:'Courier New',Consolas,Monaco,monospace;font-size:38px;font-weight:700;letter-spacing:10px;padding-left:10px;line-height:1.2;color:#07596B;user-select:all;-webkit-user-select:all;">
                    {safeCode}
                  </div>
                  <div style="margin-top:12px;display:inline-block;background-color:#FFFFFF;border:1px solid #D2EBE7;border-radius:999px;padding:5px 14px;font-size:12px;font-weight:500;color:#097A93;font-family:'Tajawal','Poppins',Arial,sans-serif;">
                    صالح لمدة 10 دقائق &nbsp;·&nbsp; Valid for 10 minutes
                  </div>
                </td>
              </tr>
            </table>

            <!-- Security notice -->
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="margin:0 0 24px 0;">
              <tr>
                <td dir="rtl" style="background-color:#FEF3C7;border:1px solid #F59E0B;border-radius:12px;padding:14px 16px;text-align:right;font-family:'Tajawal','Poppins',Arial,sans-serif;">
                  <p style="margin:0 0 4px 0;font-size:13px;font-weight:500;line-height:1.7;color:#92400E;">
                    تنبيه أمني: لا تشارك هذا الرمز مع أي شخص. إذا لم تطلبه، يمكنك تجاهل هذه الرسالة بأمان.
                  </p>
                  <p dir="ltr" style="margin:0;font-size:12px;font-weight:400;line-height:1.6;color:#92400E;text-align:left;">
                    Security notice: Never share this code with anyone. If you did not request it, ignore this email.
                  </p>
                </td>
              </tr>
            </table>

            <!-- Divider -->
            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="margin:0 0 20px 0;">
              <tr><td style="border-top:1px solid #E2E8F0;font-size:0;line-height:0;">&nbsp;</td></tr>
            </table>

            <!-- English section -->
            <div dir="ltr" style="text-align:left;font-family:'Poppins','Tajawal',Arial,'Segoe UI',sans-serif;">
              <h3 style="margin:0 0 8px 0;font-size:17px;font-weight:500;line-height:1.4;color:#222222;">{safeEn}</h3>
              <p style="margin:0;font-size:13.5px;font-weight:400;line-height:1.7;color:#555555;">
                Use the verification code above to complete your request on NABD. It expires in 10 minutes and can only be used once.
              </p>
            </div>
            """;

        return Wrap(preheader, enTitle, content);
    }

    public static string AccountExists()
    {
        const string content = """
            <div dir="rtl" style="text-align:right;font-family:'Tajawal','Poppins',Arial,'Segoe UI',sans-serif;">
              <p style="margin:0 0 8px 0;font-size:13px;font-weight:500;color:#0B8FAC;">إشعار الحساب</p>
              <h2 style="margin:0 0 12px 0;font-size:21px;font-weight:500;line-height:1.45;color:#222222;">لديك حساب بالفعل على نبض</h2>
              <p style="margin:0 0 16px 0;font-size:14px;line-height:1.85;color:#555555;">
                حاول شخص إنشاء حساب باستخدام بريدك الإلكتروني، ولديك حساب مسجّل بالفعل.
                إذا كنت أنت، سجّل الدخول مباشرة أو اختر «نسيت كلمة المرور». وإذا لم تكن أنت، يمكنك تجاهل هذه الرسالة بأمان.
              </p>
            </div>

            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="margin:18px 0;">
              <tr><td style="border-top:1px solid #E2E8F0;font-size:0;line-height:0;">&nbsp;</td></tr>
            </table>

            <div dir="ltr" style="text-align:left;font-family:'Poppins','Tajawal',Arial,'Segoe UI',sans-serif;">
              <h3 style="margin:0 0 8px 0;font-size:17px;font-weight:500;line-height:1.4;color:#222222;">You already have a NABD account</h3>
              <p style="margin:0;font-size:13.5px;line-height:1.7;color:#555555;">
                Someone tried to create an account with this email address, but you already have one.
                If it was you, sign in or choose "Forgot password". Otherwise, you can safely ignore this email.
              </p>
            </div>
            """;

        return Wrap("لديك حساب بالفعل على نبض · You already have a NABD account", "Account notice", content);
    }

    public static string Invitation()
    {
        const string content = """
            <div dir="rtl" style="text-align:right;font-family:'Tajawal','Poppins',Arial,'Segoe UI',sans-serif;">
              <p style="margin:0 0 8px 0;font-size:13px;font-weight:500;color:#0B8FAC;">مرحباً بك في فريق نبض</p>
              <h2 style="margin:0 0 12px 0;font-size:21px;font-weight:500;line-height:1.45;color:#222222;">تم إنشاء حسابك على نبض</h2>
              <p style="margin:0 0 16px 0;font-size:14px;line-height:1.85;color:#555555;">
                تم تجهيز حسابك بنجاح. للبدء، افتح صفحة تسجيل الدخول واختر «نسيت كلمة المرور» لتعيين كلمة مرور خاصة بك.
              </p>
            </div>

            <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="margin:18px 0;">
              <tr><td style="border-top:1px solid #E2E8F0;font-size:0;line-height:0;">&nbsp;</td></tr>
            </table>

            <div dir="ltr" style="text-align:left;font-family:'Poppins','Tajawal',Arial,'Segoe UI',sans-serif;">
              <h3 style="margin:0 0 8px 0;font-size:17px;font-weight:500;line-height:1.4;color:#222222;">Your NABD staff account is ready</h3>
              <p style="margin:0;font-size:13.5px;line-height:1.7;color:#555555;">
                A NABD account has been created for you. Open the sign-in page and choose "Forgot password" to set your password.
              </p>
            </div>
            """;

        return Wrap("تم إنشاء حساب لك على نبض · Your NABD staff account is ready", "Staff invitation", content);
    }

    private static string Wrap(string preheader, string title, string content) => $"""
        <!doctype html>
        <html lang="ar" dir="rtl">
        <head>
          <meta charset="UTF-8" />
          <meta name="viewport" content="width=device-width,initial-scale=1.0" />
          <meta name="color-scheme" content="light only" />
          <meta name="supported-color-schemes" content="light only" />
          <title>NABD نبض — {WebUtility.HtmlEncode(title)}</title>
        </head>
        <body style="margin:0;padding:0;background-color:#F8FAFC;color:#444444;-webkit-font-smoothing:antialiased;font-family:'Tajawal','Poppins',Arial,'Segoe UI',sans-serif;">
          <!-- Hidden inbox preheader -->
          <div style="display:none;font-size:1px;line-height:1px;max-height:0;max-width:0;opacity:0;overflow:hidden;mso-hide:all;">
            {preheader}&nbsp;&#847;&zwnj;&nbsp;&#847;&zwnj;&nbsp;&#847;&zwnj;&nbsp;&#847;&zwnj;&nbsp;&#847;&zwnj;
          </div>

          <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="background-color:#F8FAFC;padding:28px 14px;">
            <tr>
              <td align="center">
                <!-- Main card -->
                <table role="presentation" width="100%" cellspacing="0" cellpadding="0" border="0" style="max-width:560px;background-color:#FFFFFF;border:1px solid #E2E8F0;border-radius:18px;overflow:hidden;box-shadow:0 8px 28px rgba(7,89,107,0.08);">
                  <!-- Top brand accent strip -->
                  <tr>
                    <td style="height:5px;background:#0B8FAC;background-image:linear-gradient(90deg,#07596B 0%,#0B8FAC 55%,#7BC1B7 100%);font-size:0;line-height:0;">&nbsp;</td>
                  </tr>

                  <!-- Brand header -->
                  <tr>
                    <td align="center" style="background-color:#097A93;background-image:linear-gradient(135deg,#07596B 0%,#097A93 52%,#0B8FAC 100%);padding:28px 24px 24px 24px;">
                      <table role="presentation" cellspacing="0" cellpadding="0" border="0">
                        <tr>
                          <td align="center" style="background-color:#FFFFFF;border-radius:999px;padding:6px;line-height:0;box-shadow:0 4px 14px rgba(0,0,0,0.16);">
                            <img src="cid:{LogoCid}" width="52" height="52" alt="NABD نبض" style="display:block;width:52px;height:52px;border:0;border-radius:999px;outline:none;" />
                          </td>
                        </tr>
                      </table>
                      <div style="margin-top:12px;font-family:'Poppins','Tajawal',Arial,sans-serif;font-size:22px;font-weight:500;letter-spacing:0.6px;color:#FFFFFF;">
                        NABD <span style="opacity:0.75;font-weight:400;">|</span> نبض
                      </div>
                      <div style="margin-top:4px;font-family:'Tajawal','Poppins',Arial,sans-serif;font-size:12.5px;font-weight:400;color:#D2EBE7;">
                        صحتك أولويتنا &nbsp;·&nbsp; Your health is our priority
                      </div>
                    </td>
                  </tr>

                  <!-- Body -->
                  <tr>
                    <td style="padding:32px 28px 30px 28px;background-color:#FFFFFF;">
                      {content}
                    </td>
                  </tr>

                  <!-- Footer matching NABD #333333 bar -->
                  <tr>
                    <td align="center" style="background-color:#333333;padding:20px 24px;text-align:center;font-family:'Tajawal','Poppins',Arial,sans-serif;">
                      <p style="margin:0 0 6px 0;font-size:12px;line-height:1.6;color:#D2EBE7;">
                        في حالات الطوارئ الطبية داخل مصر اتصل بـ <strong style="color:#FFFFFF;font-weight:500;">123</strong>
                        &nbsp;·&nbsp;
                        <span dir="ltr">Emergencies in Egypt: call <strong style="color:#FFFFFF;font-weight:500;">123</strong></span>
                      </p>
                      <p style="margin:0 0 8px 0;font-size:11.5px;line-height:1.6;color:#BDBDBD;">
                        هذه رسالة تلقائية، يُرجى عدم الرد عليها · Automated message, please do not reply
                      </p>
                      <p style="margin:0;font-size:11px;color:#9CA3AF;">
                        © 2026 NABD نبض · جميع الحقوق محفوظة
                      </p>
                    </td>
                  </tr>
                </table>
              </td>
            </tr>
          </table>
        </body>
        </html>
        """;
}
