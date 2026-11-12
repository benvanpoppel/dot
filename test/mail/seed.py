"""Put test mail on the test IMAP server, and report what it holds.

  seed.py PORT init        two messages in INBOX, and an Archive mailbox
  seed.py PORT new         one more message arrives
  seed.py PORT dump BOX    the mailbox's messages as JSON: [[subject, flags]]
"""
import imaplib, json, re, sys
from email.message import EmailMessage

port, action = int(sys.argv[1]), sys.argv[2]
m = imaplib.IMAP4("127.0.0.1", port)
m.login("demouser", "demopass")

def message(subject, sender, date, mid, text=None, html=None, attachment=None, to="Demo User <demouser@example.com>", cc=None):
    e = EmailMessage()
    e["Subject"], e["From"], e["To"], e["Date"], e["Message-ID"] = subject, sender, to, date, mid
    if cc: e["Cc"] = cc
    if text is not None:
        e.set_content(text)
        if html: e.add_alternative(html, subtype="html")
    else:
        e.set_content(html, subtype="html")
    if attachment: e.add_attachment(attachment[1], maintype="text", subtype="plain", filename=attachment[0])
    return e.as_bytes()

if action == "init":
    m.create("Archive")
    m.append("INBOX", None, None, message(
        "Newsletter", "News <news@example.com>", "Wed, 11 Nov 2026 18:00:00 +0000", "<news1@example.com>",
        html="<html><body><h1>Big news</h1><p>Only <i>HTML</i> here.</p></body></html>"))
    m.append("INBOX", None, None, message(
        "Lunch on Friday?", "Ada Lovelace <ada@example.com>", "Thu, 12 Nov 2026 08:30:00 +1100", "<lunch1@example.com>",
        text="Hi,\n\nAre you free for lunch on Friday? The usual place.\nBring the notes.\n\nAda\n",
        html="<p>Hi</p>", attachment=("menu.txt", b"menu text\n"),
        to="Demo User <demouser@example.com>, bob@example.com", cc="carol@example.com"))
elif action == "new":
    m.append("INBOX", None, None, message(
        "Fresh arrival", "Grace <grace@example.com>", "Thu, 12 Nov 2026 12:00:00 +1100", "<fresh1@example.com>",
        text="Just in.\n"))
elif action == "dump":
    typ, d = m.select(sys.argv[3], readonly=True)
    out = []
    if typ == "OK" and int(d[0]) > 0:
        typ, d = m.fetch("1:*", "(FLAGS BODY.PEEK[HEADER.FIELDS (SUBJECT)])")
        for x in d:
            if isinstance(x, tuple):
                flags = re.search(rb"FLAGS \(([^)]*)\)", x[0]).group(1).decode().split()
                out.append([x[1].decode().strip().replace("Subject: ", ""), flags])
    print(json.dumps(out))
