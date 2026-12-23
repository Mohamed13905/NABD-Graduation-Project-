using MimeKit;
using Nabd.Application;
using Nabd.Infrastructure.Mail;

namespace Nabd.Infrastructure.Tests;

public class EmailTests
{
    [Fact]
    public void Gmail_message_embeds_nabd_logo_inline_with_plain_and_html_bodies()
    {
        var settings = new GmailOtpSettings
        {
            SenderName = "NABD نبض",
            Username = "sender@example.com",
            AppPassword = "abcd efgh ijkl mnop",
        };
        var email = new EmailMessage(
            "patient@example.com",
            "NABD نبض: Your email confirmation code",
            "123456",
            "<html><body><img src=\"cid:nabd-logo\" /><div>123456</div></body></html>");

        using var mime = GmailSender.BuildMessage(settings, email);

        Assert.Equal(email.Subject, mime.Subject);
        Assert.Equal("123456", mime.TextBody);
        Assert.Contains("cid:nabd-logo", mime.HtmlBody);

        var logo = mime.BodyParts.OfType<MimePart>().Single(p => p.ContentId == "nabd-logo");
        Assert.Equal("image/png", logo.ContentType.MimeType);
        Assert.Equal(ContentDisposition.Inline, logo.ContentDisposition?.Disposition);
        Assert.NotNull(logo.Content);
        using var bytes = new MemoryStream();
        logo.Content!.DecodeTo(bytes);
        Assert.True(bytes.Length > 8);
        Assert.Equal([0x89, 0x50, 0x4E, 0x47], bytes.ToArray()[..4]);
    }

    [Fact]
    public void Gmail_message_omits_logo_when_html_does_not_reference_it()
    {
        var settings = new GmailOtpSettings
        {
            SenderName = "NABD نبض",
            Username = "sender@example.com",
            AppPassword = "abcd efgh ijkl mnop",
        };
        var email = new EmailMessage("patient@example.com", "Plain subject", "Plain body");

        using var mime = GmailSender.BuildMessage(settings, email);

        Assert.Equal("Plain body", mime.TextBody);
        Assert.Null(mime.HtmlBody);
        Assert.DoesNotContain(mime.BodyParts.OfType<MimePart>(), p => p.ContentId == "nabd-logo");
    }
}
