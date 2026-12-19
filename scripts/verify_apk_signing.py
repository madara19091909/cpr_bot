"""Verify the release APK. For the ordinary APK workflow only, --sign-if-needed
repairs a genuine signer mismatch using the already configured keystore.
Never upload a release until its signer, package and version are verified.
"""
import argparse
import hashlib
import os
import pathlib
import re
import subprocess
import tempfile

ROOT = pathlib.Path('.').resolve()
APK = ROOT/'build/app/outputs/flutter-apk/app-release.apk'
KEYSTORE = ROOT/'android/app/damar-release.jks'
REQUIRED = ('ANDROID_STORE_PASSWORD', 'ANDROID_KEY_ALIAS', 'ANDROID_KEY_PASSWORD')
PACKAGE = 'com.damarcr.damarccrr'


def normalize_digest(value):
    value = re.sub(r'[:\s]', '', value).lower()
    if not re.fullmatch(r'[0-9a-f]{64}', value):
        raise SystemExit('Invalid SHA-256 certificate fingerprint format.')
    return value


def signer_digests(output):
    # Account for legacy numbered signer labels, and SDK-range signer labels
    # emitted by newer apksigner builds. Never match source-stamp or public-key
    # digests, which are not the APK's application-signing certificate.
    values = re.findall(
        r'^[ \t]*(?:V\d+(?:\.\d+)?[ \t]+)?Signer(?:[ \t]+#\d+|[ \t]+\([^\r\n]*\))?[ \t]*:?[ \t]+certificate[ \t]+SHA-256[ \t]+digest:[ \t]*([0-9a-fA-F:]+)[ \t]*$',
        output, re.M)
    return {normalize_digest(v) for v in values}


def capture(*args):
    result = subprocess.run([str(x) for x in args], capture_output=True, text=True)
    if result.returncode:
        # No command-line or environment values containing passwords are printed.
        print('Tool failed:', pathlib.Path(str(args[0])).name)
        print(result.stderr.strip()[:4000])
        raise SystemExit('APK/signing verification command failed.')
    return result.stdout


def expected_certificate():
    if not KEYSTORE.is_file():
        raise SystemExit('Release keystore was not prepared: run scripts/android_config.py first.')
    missing = [k for k in REQUIRED if not os.environ.get(k)]
    if missing:
        raise SystemExit('Missing signing secrets: '+', '.join(missing))
    # Hash the exact exported DER certificate, not keytool's stdout.
    with tempfile.TemporaryDirectory() as temp:
        cert = pathlib.Path(temp)/'certificate.der'
        capture('keytool', '-exportcert', '-keystore', KEYSTORE,
                '-storepass:env', 'ANDROID_STORE_PASSWORD',
                '-alias', os.environ['ANDROID_KEY_ALIAS'], '-file', cert)
        expected = hashlib.sha256(cert.read_bytes()).hexdigest()
    pin = os.environ.get('ANDROID_CERT_SHA256', '').strip()
    if pin and normalize_digest(pin) != expected:
        raise SystemExit('Pinned certificate does not match the configured keystore. Do not create or use a different key.')
    marker = ROOT/'android/app/.damar-signing.sha256'
    if marker.is_file() and marker.read_text().strip().lower() != expected:
        print('Notice: saved fingerprint differs from the exact DER certificate; using verified DER certificate.')
    return expected


def sdk_tools():
    sdk = pathlib.Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '/nonexistent')
    candidates = sorted((sdk/'build-tools').glob('*'),
                        key=lambda p: tuple(int(x) for x in re.findall(r'\d+',p.name)), reverse=True)
    for directory in candidates:
        if (directory/'apksigner').is_file() and (directory/'aapt').is_file():
            print('Android Build Tools:', directory.name)
            return directory/'apksigner', directory/'aapt'
    raise SystemExit('Android SDK apksigner/aapt not found.')


def validate_package(aapt, apk, version_code):
    result = capture(aapt, 'dump', 'badging', apk)
    match = re.search(r"^package:.*?\bname='([^']+)'.*?\bversionCode='([^']+)'",result,re.M)
    if not match or match.group(1) != PACKAGE or match.group(2) != version_code:
        raise SystemExit('APK applicationId or versionCode does not match the project.')


def read_signers(apksigner, apk):
    output = capture(apksigner,'verify','--verbose','--print-certs',apk)
    certs = signer_digests(output)
    count = re.search(r'^Number of signers:\s*(\d+)\s*$',output,re.M)
    if not certs:
        print(output[:5000])
        raise SystemExit('Could not extract the APK signing certificate; not accepting an unknown signature.')
    if len(certs) != 1 or (count and int(count.group(1)) != 1):
        print('Detected signer fingerprints:', ', '.join(sorted(certs)))
        raise SystemExit('Unexpected multiple APK signers; manual inspection required.')
    return next(iter(certs))


def sign_again(apksigner, aapt, version, expected):
    # Explicit, normal APK builds only. Use the SAME configured key.
    # Keep the original untouched until the replacement passes verification.
    with tempfile.TemporaryDirectory(dir=APK.parent) as temp:
        signed = pathlib.Path(temp)/'app-release.apk'
        capture(apksigner, 'sign', '--ks', KEYSTORE,
                '--ks-key-alias', os.environ['ANDROID_KEY_ALIAS'],
                '--ks-pass','env:ANDROID_STORE_PASSWORD',
                '--key-pass','env:ANDROID_KEY_PASSWORD',
                '--out', signed, APK)
        repaired = read_signers(apksigner, signed)
        print('Re-signed APK SHA-256 certificate:', repaired)
        if repaired != expected:
            raise SystemExit('Re-signed APK still has a different certificate. Not publishing.')
        validate_package(aapt, signed, version)
        signed.replace(APK)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--sign-if-needed',action='store_true',
                        help='Normal APK workflow only: repair mismatch using configured key.')
    args = parser.parse_args()
    version = re.search(r'^version:\s*[^\s]+\+(\d+)\s*$',(ROOT/'pubspec.yaml').read_text(),re.M)
    if not version or not APK.is_file():
        raise SystemExit('Missing APK or pubspec build number.')
    version = version.group(1)
    expected = expected_certificate()
    print('Configured certificate SHA-256:', expected)
    apksigner, aapt = sdk_tools()
    validate_package(aapt, APK, version)
    actual = read_signers(apksigner, APK)
    print('Built APK certificate SHA-256:', actual)
    if actual != expected:
        if not args.sign_if_needed:
            raise SystemExit('APK certificate does not match. Check Gradle signing config; no APK published.')
        print('Actual signer mismatch; using the configured release keystore to sign the APK explicitly.')
        sign_again(apksigner, aapt, version, expected)
    # Re-verify exactly the file that will be published, even after correction.
    if read_signers(apksigner,APK) != expected:
        raise SystemExit('Final certificate mismatch; no APK published.')
    validate_package(aapt,APK,version)
    (APK.parent/'APK-SIGNING-SHA256.txt').write_text(
        'Application ID: '+PACKAGE+'\n'
        'Version code: '+version+'\n'
        'Certificate SHA-256: '+expected+'\n'
        'APK SHA-256: '+hashlib.sha256(APK.read_bytes()).hexdigest()+'\n')
    print('Verified final release APK: package, version, and signing certificate.')


if __name__ == '__main__':
    main()
