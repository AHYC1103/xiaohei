#!/usr/bin/env bash
# 一键生成一整套测试用数字证书（自建 PKI）
# 用法：bash tools/make-certs.sh   产物：certs/
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="certs"
PASS="simpleauth"
rm -rf "$OUT"
mkdir -p "$OUT"/{ca,server,client,codesign,email,document,tsa,iot,selfsigned,ssh,pgp,jwt,conf}

CNF="$OUT/conf"
DAYS_CA_ROOT=7300
DAYS_CA_INT=3650
DAYS_LEAF=397

echo "==> 1/10 根 CA（RSA 4096，20 年）"
openssl req -x509 -newkey rsa:4096 -sha256 -nodes \
  -days $DAYS_CA_ROOT \
  -keyout "$OUT/ca/root-ca.key" -out "$OUT/ca/root-ca.crt" \
  -subj "/C=CN/ST=Zhejiang/L=Quzhou/O=SimpleAuth Test PKI/OU=Root/CN=SimpleAuth Test Root CA/emailAddress=root@example.local" \
  -addext "basicConstraints=critical,CA:TRUE,pathlen:1" \
  -addext "keyUsage=critical,keyCertSign,cRLSign" \
  -addext "subjectKeyIdentifier=hash" 2>/dev/null

echo "==> 2/10 中间 CA（RSA 3072，10 年）"
openssl req -new -newkey rsa:3072 -sha256 -nodes \
  -keyout "$OUT/ca/intermediate.key" -out "$OUT/ca/intermediate.csr" \
  -subj "/C=CN/O=SimpleAuth Test PKI/OU=Intermediate/CN=SimpleAuth Test Intermediate CA" 2>/dev/null

cat > "$CNF/intermediate.ext" <<'EOF'
basicConstraints=critical,CA:TRUE,pathlen:0
keyUsage=critical,keyCertSign,cRLSign
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF

openssl x509 -req -in "$OUT/ca/intermediate.csr" -sha256 -days $DAYS_CA_INT \
  -CA "$OUT/ca/root-ca.crt" -CAkey "$OUT/ca/root-ca.key" -CAcreateserial \
  -extfile "$CNF/intermediate.ext" -out "$OUT/ca/intermediate.crt" 2>/dev/null

cat "$OUT/ca/intermediate.crt" "$OUT/ca/root-ca.crt" > "$OUT/ca/chain.pem"

# 通用签发函数：issue <名字> <输出目录> <CN> <subject> <ext文件> [天数]
issue() {
  local name="$1" dir="$2" cn="$3" subj="$4" ext="$5" days="${6:-$DAYS_LEAF}"
  openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
    -keyout "$dir/$name.key" -out "$dir/$name.csr" -subj "$subj" 2>/dev/null
  openssl x509 -req -in "$dir/$name.csr" -sha256 -days "$days" \
    -CA "$OUT/ca/intermediate.crt" -CAkey "$OUT/ca/intermediate.key" -CAcreateserial \
    -extfile "$CNF/$ext" -out "$dir/$name.crt" 2>/dev/null
  cat "$dir/$name.crt" "$OUT/ca/chain.pem" > "$dir/$name-fullchain.pem"
  rm -f "$dir/$name.csr"
}

echo "==> 3/10 服务器证书（TLS，含 SAN）"
cat > "$CNF/server.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:localhost,DNS:simpleauth.local,DNS:*.simpleauth.local,IP:127.0.0.1,IP:192.168.1.10
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "server" "$OUT/server" "localhost" "/C=CN/O=SimpleAuth Test PKI/OU=Server/CN=localhost" "server.ext"

echo "==> 4/10 通配符证书"
cat > "$CNF/wildcard.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:*.example.local,DNS:example.local
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "wildcard" "$OUT/server" "*.example.local" "/C=CN/O=SimpleAuth Test PKI/OU=Server/CN=*.example.local" "wildcard.ext"

echo "==> 5/10 客户端证书（mTLS）"
cat > "$CNF/client.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=clientAuth
subjectAltName=email:client@example.local
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "client" "$OUT/client" "test-client" "/C=CN/O=SimpleAuth Test PKI/OU=Client/CN=test-client/emailAddress=client@example.local" "client.ext"

echo "==> 6/10 代码签名证书（Windows Authenticode + 通用）"
cat > "$CNF/codesign.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=codeSigning,1.3.6.1.4.1.311.2.1.22
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "codesign" "$OUT/codesign" "SimpleAuth Code Signing" "/C=CN/O=SimpleAuth Test PKI/OU=CodeSign/CN=SimpleAuth Code Signing" "codesign.ext" 1095

echo "==> 7/10 邮件证书 / 文档签名证书 / 时间戳证书"
cat > "$CNF/smime.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=emailProtection
subjectAltName=email:test@example.local
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "smime" "$OUT/email" "test@example.local" "/C=CN/O=SimpleAuth Test PKI/OU=Mail/CN=Test User/emailAddress=test@example.local" "smime.ext" 730

cat > "$CNF/docsign.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,nonRepudiation
extendedKeyUsage=1.2.840.113583.1.1.5,1.3.6.1.4.1.311.10.3.12
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "doc-sign" "$OUT/document" "Document Signer" "/C=CN/O=SimpleAuth Test PKI/OU=DocSign/CN=Document Signer" "docsign.ext" 1095

cat > "$CNF/tsa.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,timeStamping
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "tsa" "$OUT/tsa" "SimpleAuth TSA" "/C=CN/O=SimpleAuth Test PKI/OU=TSA/CN=SimpleAuth Timestamp Authority" "tsa.ext" 1825

echo "==> 8/10 物联网设备证书 / 纯自签名证书"
cat > "$CNF/iot.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=clientAuth
subjectAltName=DNS:device-0001.local,URI:urn:dev:mac:02-00-00-00-00-01
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "device-0001" "$OUT/iot" "device-0001" "/C=CN/O=SimpleAuth Test PKI/OU=IoT/CN=device-0001" "iot.ext" 3650

openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 365 \
  -keyout "$OUT/selfsigned/selfsigned.key" -out "$OUT/selfsigned/selfsigned.crt" \
  -subj "/C=CN/O=Self/CN=selfsigned.local" \
  -addext "subjectAltName=DNS:selfsigned.local,IP:127.0.0.1" \
  -addext "basicConstraints=critical,CA:FALSE" \
  -addext "keyUsage=critical,digitalSignature,keyEncipherment" \
  -addext "extendedKeyUsage=serverAuth" 2>/dev/null

echo "==> 9/10 PKCS#12 / JKS 打包"
p12() { # p12 <key> <crt> <out> <friendly>
  openssl pkcs12 -export -inkey "$1" -in "$2" -certfile "$OUT/ca/chain.pem" \
    -out "$3" -name "$4" -passout "pass:$PASS" 2>/dev/null
}
p12 "$OUT/server/server.key" "$OUT/server/server.crt" "$OUT/server/server.p12" "simpleauth-server"
p12 "$OUT/client/client.key" "$OUT/client/client.crt" "$OUT/client/client.p12" "simpleauth-client"
p12 "$OUT/codesign/codesign.key" "$OUT/codesign/codesign.crt" "$OUT/codesign/codesign.p12" "simpleauth-codesign"
p12 "$OUT/email/smime.key" "$OUT/email/smime.crt" "$OUT/email/smime.p12" "simpleauth-smime"
p12 "$OUT/ca/intermediate.key" "$OUT/ca/intermediate.crt" "$OUT/ca/intermediate.p12" "simpleauth-intermediate"

keytool -importkeystore -noprompt \
  -srckeystore "$OUT/server/server.p12" -srcstoretype PKCS12 -srcstorepass "$PASS" \
  -destkeystore "$OUT/server/server.jks" -deststoretype PKCS12 -deststorepass "$PASS" \
  -destkeypass "$PASS" 2>/dev/null

echo "==> 10/10 SSH CA / PGP / JWT 密钥"
SSH="$OUT/ssh"
ssh-keygen -q -t ed25519 -N "" -C "simpleauth-ssh-ca" -f "$SSH/ssh-ca"
ssh-keygen -q -t ed25519 -N "" -C "host:simpleauth.local" -f "$SSH/host-key"
ssh-keygen -q -s "$SSH/ssh-ca" -I "host-simpleauth.local" -h -n "simpleauth.local,localhost" -V -5m:+365d "$SSH/host-key.pub"
ssh-keygen -q -t ed25519 -N "" -C "user:blacktest" -f "$SSH/user-key"
ssh-keygen -q -s "$SSH/ssh-ca" -I "user-blacktest" -n "blacktest" -V -5m:+90d "$SSH/user-key.pub"

export GNUPGHOME="$PWD/$OUT/pgp/gnupg"
mkdir -p "$GNUPGHOME"; chmod 700 "$GNUPGHOME"
gpg --batch --pinentry-mode loopback --passphrase "" \
  --quick-generate-key "SimpleAuth Test <test@example.local>" ed25519 sign 2y >/dev/null 2>&1
gpg --armor --export "test@example.local" > "$OUT/pgp/public.asc"
gpg --batch --pinentry-mode loopback --passphrase "" --armor --export-secret-keys "test@example.local" > "$OUT/pgp/private.asc"

openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$OUT/jwt/rsa-private.pem" 2>/dev/null
openssl rsa -in "$OUT/jwt/rsa-private.pem" -pubout -out "$OUT/jwt/rsa-public.pem" 2>/dev/null
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$OUT/jwt/ec-private.pem" 2>/dev/null
openssl ec -in "$OUT/jwt/ec-private.pem" -pubout -out "$OUT/jwt/ec-public.pem" 2>/dev/null

echo "==> 自检"
for c in $(find "$OUT" -name "*.crt" | sort); do
  printf "%-44s " "${c#$OUT/}"
  openssl x509 -in "$c" -noout -subject -enddate | tr '\n' ' '
  echo
done
echo
echo "完成。产物在 $(pwd)/$OUT"
