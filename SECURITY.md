# Security notes

What this package changes, and why it's scoped the way it is:

- **Listeners:** two TCP listeners bound to **127.0.0.1 only** (ports 1043 and 1044). They're never reachable from the network. Port 1043 reads and discards the SDK's progress request. Port 1044 returns a small JSON progress object, with CORS restricted to the Armoury Crate page origin (`http://127.0.0.1:1042` / `http://localhost:1042`).
- **Privileges:** the shim runs as the signed-in user, **not elevated**, from `C:\ProgramData\RyujinFix\bin`. Only Administrators and SYSTEM can write to that folder.
- **Admin rights:** needed once, by the installer, for three things: the media folder under `Program Files (x86)\ASUS\ArmouryDevice\view\externalFiles\aio\<model>`, where your account gets **Modify on that single folder only**; one `<script>` tag plus one JS file in the Ryujin page folder; and the scheduled task.
- **Never changed:** antivirus or firewall settings, ASUS services, DLLs or firmware, fan/pump profiles.
- **Unsigned scripts:** they're intentionally short and plain text so anyone can review them before running.

Found a security problem? Please open a GitHub issue without exploit details, or contact the maintainer privately.
