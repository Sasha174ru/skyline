"""Repackage the static generic ARM64 release for OpenWrt Filogic. Python 3.10+."""
import gzip, hashlib, io, pathlib, struct, sys, tarfile, zlib
src = pathlib.Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(src).hexdigest() == '9980d49bcc08030a42ffd85fefd2df9ae1e216974a9f8e67b419aedd9e6460eb'
stream = zlib.decompressobj(31)
control = stream.decompress(src)
data = stream.unused_data
with tarfile.open(fileobj=io.BytesIO(src)) as pkg:
    binary = pkg.extractfile('usr/bin/tachyon').read()
    assert binary[:6] == b'\x7fELF\x02\x01' and binary[18:20] == b'\xb7\x00'
    assert all(struct.unpack_from('<I', binary, 64+56*i)[0] not in (2,3)
               for i in range(struct.unpack_from('<H',binary,56)[0]))
    offset = pkg.getmember('.PKGINFO').offset_data
    info = pkg.extractfile('.PKGINFO').read()
    assert hashlib.sha256(data).hexdigest().encode() in info
    new = info.replace(b'aarch64_generic', b'aarch64_cortex-a53')
    assert len(new) < 512
    header = tarfile.TarInfo.frombuf(control[offset-512:offset], 'utf8', 'strict')
    header.size = len(new)
    prefix = control[:offset-512].replace(hashlib.sha1(info).hexdigest().encode(),
                                          hashlib.sha1(new).hexdigest().encode())
    updated = prefix + header.tobuf() + new.ljust(512,b'\0') + control[offset+512:]
    out = gzip.compress(updated, mtime=0) + data
    with tarfile.open(fileobj=io.BytesIO(out)) as result:
        assert result.getnames() == pkg.getnames()
        for f in result:
            if f.isfile():
                content = result.extractfile(f).read()
                assert content == (new if f.name == '.PKGINFO' else pkg.extractfile(f.name).read())
                assert hashlib.sha1(content).hexdigest() == f.pax_headers['APK-TOOLS.checksum.SHA1']
pathlib.Path(sys.argv[2]).write_bytes(out)
