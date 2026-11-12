"""A test SMTP server: accepts anything, writes each message to a folder."""
import asyncio, sys, os, time
from aiosmtpd.controller import Controller
out = sys.argv[2]
os.makedirs(out, exist_ok=True)
class Sink:
    async def handle_DATA(self, server, session, envelope):
        name = os.path.join(out, "%d-%d.eml" % (time.time() * 1000, os.getpid()))
        with open(name, "wb") as f:
            f.write(b"X-Envelope-From: " + envelope.mail_from.encode() + b"\r\n")
            f.write(b"X-Envelope-To: " + ",".join(envelope.rcpt_tos).encode() + b"\r\n")
            f.write(envelope.content)
        return "250 OK"
c = Controller(Sink(), hostname="127.0.0.1", port=int(sys.argv[1]))
c.start()
print("smtp sink on", sys.argv[1], flush=True)
while True: time.sleep(3600)
