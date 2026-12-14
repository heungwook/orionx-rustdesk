# Signs an edition JSON into RustDesk's custom.txt format with the config-signing key:
#   base64(signature(64) || message), libsodium combined signature, standard base64.
#
# Usage:
#   make_custom_txt.py <key> [<edition.json> <custom.txt>]
#
# <key> is either
#   keychain:<service>  the release key, kept in the macOS login keychain (account
#                       "orionx-config-signing"); created there on first use
#   <file>              a test key file (base64 seed); created with mode 0600 on first use
#
# Prints only the PUBLIC key (it goes into the patch's KEY constant). The private seed never
# appears on a command line: the keychain is written through `security -i` on stdin.
# Needs PyNaCl (pip install pynacl); run with python -I.
import base64, json, os, subprocess, sys
from nacl.signing import SigningKey, VerifyKey

ACCOUNT = "orionx-config-signing"


def load_or_create(spec):
    if spec.startswith("keychain:"):
        service = spec[len("keychain:"):]
        r = subprocess.run(["security", "find-generic-password", "-s", service, "-a", ACCOUNT, "-w"],
                           capture_output=True, text=True)
        if r.returncode == 0:
            return SigningKey(base64.b64decode(r.stdout.strip()))
        sk = SigningKey.generate()
        seed = base64.b64encode(bytes(sk)).decode()
        cmd = f'add-generic-password -s "{service}" -a "{ACCOUNT}" -l "OrionX config-signing key" -w "{seed}"\n'
        w = subprocess.run(["security", "-i"], input=cmd, capture_output=True, text=True)
        if w.returncode != 0:
            sys.exit("could not store the key in the keychain: " + w.stderr.strip())
        print("created a new key in the keychain, service", service)
        return sk
    if not os.path.exists(spec):
        sk = SigningKey.generate()
        fd = os.open(spec, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        os.write(fd, base64.b64encode(bytes(sk)))
        os.close(fd)
    return SigningKey(base64.b64decode(open(spec).read().strip()))


sk = load_or_create(sys.argv[1])
pk = base64.b64encode(bytes(sk.verify_key)).decode()
print("public key:", pk)
if len(sys.argv) > 3:
    cfg = json.load(open(sys.argv[2]))
    msg = json.dumps(cfg, separators=(",", ":"), ensure_ascii=False).encode()
    signed = sk.sign(msg)
    VerifyKey(base64.b64decode(pk)).verify(signed)  # self-check
    with open(sys.argv[3], "w") as f:
        f.write(base64.b64encode(bytes(signed)).decode())
    print("wrote", sys.argv[3], len(signed), "bytes signed")
