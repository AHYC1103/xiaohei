#!/usr/bin/env bash
# 一键生成一整套测试用数字证书（自建 PKI）
# 用法：
#   bash tools/make-certs.sh
#   CERTS_SANS="192.168.1.50,api.example.com" CERTS_OWNER="张三" bash tools/make-certs.sh
# 产物：certs/（可用 CERTS_OUT 改）
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="${CERTS_OUT:-certs}"
PASS="${CERTS_PASS:-simpleauth}"
# 服务器证书绑定的地址，逗号分隔；域名进 DNS:，IP 进 IP:
SANS="${CERTS_SANS:-localhost,simpleauth.local,*.simpleauth.local,127.0.0.1,192.168.1.10}"
OWNER="${CERTS_OWNER:-Test User}"
ORG="${CERTS_ORG:-SimpleAuth Test PKI}"
C="${CERTS_C:-CN}"
ST="${CERTS_ST:-Zhejiang}"
L="${CERTS_L:-Quzhou}"
MAIL="${CERTS_MAIL:-test@example.local}"

DAYS_CA_ROOT=7300
DAYS_CA_INT=3650
DAYS_LEAF=397

san_of() {
  local out="" e
  IFS=',' read -ra arr <<< "$1"
  for e in "${arr[@]}"; do
    e="$(echo "$e" | sed 's/^ *//;s/ *$//')"
    [[ -z "$e" ]] && continue
    if [[ "$e" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ || "$e" == *:* ]]; then
      out+="IP:$e,"
    else
      out+="DNS:$e,"
    fi
  done
  printf '%s' "${out%,}"
}

rm -rf "$OUT"
mkdir -p "$OUT"/{ca,server,client,codesign,email,document,tsa,iot,selfsigned,ssh,pgp,jwt,conf}
CNF="$OUT/conf"

echo "==> 1/10 根 CA（RSA 4096，20 年）"
openssl req -x509 -newkey rsa:4096 -sha256 -nodes -utf8 \
  -days $DAYS_CA_ROOT \
  -keyout "$OUT/ca/root-ca.key" -out "$OUT/ca/root-ca.crt" \
  -subj "/C=$C/ST=$ST/L=$L/O=$ORG/OU=Root/CN=$ORG Root CA/emailAddress=$MAIL" \
  -addext "basicConstraints=critical,CA:TRUE,pathlen:1" \
  -addext "keyUsage=critical,keyCertSign,cRLSign" \
  -addext "subjectKeyIdentifier=hash" 2>/dev/null

echo "==> 2/10 中间 CA（RSA 3072，10 年）"
openssl req -new -newkey rsa:3072 -sha256 -nodes -utf8 \
  -keyout "$OUT/ca/intermediate.key" -out "$OUT/ca/intermediate.csr" \
  -subj "/C=$C/O=$ORG/OU=Intermediate/CN=$ORG Intermediate CA" 2>/dev/null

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

issue() { # issue <名字> <目录> <subject> <ext文件> [天数]
  local name="$1" dir="$2" subj="$3" ext="$4" days="${5:-$DAYS_LEAF}"
  openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -utf8 \
    -keyout "$dir/$name.key" -out "$dir/$name.csr" -subj "$subj" 2>/dev/null
  openssl x509 -req -in "$dir/$name.csr" -sha256 -days "$days" \
    -CA "$OUT/ca/intermediate.crt" -CAkey "$OUT/ca/intermediate.key" -CAcreateserial \
    -extfile "$CNF/$ext" -out "$dir/$name.crt" 2>/dev/null
  cat "$dir/$name.crt" "$OUT/ca/chain.pem" > "$dir/$name-fullchain.pem"
  rm -f "$dir/$name.csr"
}

echo "==> 3/10 服务器证书（TLS，SAN=$SANS）"
cat > "$CNF/server.ext" <<EOF
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=$(san_of "$SANS")
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "server" "$OUT/server" "/C=$C/O=$ORG/OU=Server/CN=$OWNER" "server.ext"

echo "==> 4/10 通配符证书"
cp "$CNF/server.ext" "$CNF/wildcard.ext"
issue "wildcard" "$OUT/server" "/C=$C/O=$ORG/OU=Server/CN=$OWNER" "wildcard.ext"

echo "==> 5/10 客户端证书（mTLS）"
cat > "$CNF/client.ext" <<EOF
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=clientAuth
subjectAltName=email:$MAIL
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "client" "$OUT/client" "/C=$C/O=$ORG/OU=Client/CN=$OWNER/emailAddress=$MAIL" "client.ext"

echo "==> 6/10 代码签名证书"
cat > "$CNF/codesign.ext" <<EOF
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=codeSigning,1.3.6.1.4.1.311.10.3.3
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "codesign" "$OUT/codesign" "/C=$C/O=$ORG/OU=CodeSign/CN=$OWNER" "codesign.ext" 1095

echo "==> 7/10 邮件 / 文档签名 / 时间戳证书"
cat > "$CNF/smime.ext" <<EOF
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=emailProtection
subjectAltName=email:$MAIL
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "smime" "$OUT/email" "/C=$C/O=$ORG/OU=Mail/CN=$OWNER/emailAddress=$MAIL" "smime.ext" 730

cat > "$CNF/docsign.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,nonRepudiation
extendedKeyUsage=1.2.840.113583.1.1.5,1.3.6.1.4.1.311.10.3.12
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "doc-sign" "$OUT/document" "/C=$C/O=$ORG/OU=DocSign/CN=$OWNER" "docsign.ext" 1095

cat > "$CNF/tsa.ext" <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,timeStamping
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "tsa" "$OUT/tsa" "/C=$C/O=$ORG/OU=TSA/CN=$OWNER Timestamp" "tsa.ext" 1825

echo "==> 8/10 物联网设备证书 / 纯自签名"
cat > "$CNF/iot.ext" <<EOF
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature
extendedKeyUsage=clientAuth
subjectAltName=$(san_of "device-0001.local")
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid,issuer
EOF
issue "device-0001" "$OUT/iot" "/C=$C/O=$ORG/OU=IoT/CN=device-0001" "iot.ext" 3650

openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -utf8 -days 365 \
  -keyout "$OUT/selfsigned/selfsigned.key" -out "$OUT/selfsigned/selfsigned.crt" \
  -subj "/C=$C/O=$ORG/CN=$OWNER" \
  -addext "subjectAltName=$(san_of "$SANS")" \
  -addext "basicConstraints=critical,CA:FALSE" \
  -addext "keyUsage=critical,digitalSignature,keyEncipherment" \
  -addext "extendedKeyUsage=serverAuth" 2>/dev/null

echo "==> 9/10 PKCS#12 / JKS"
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

echo "==> 10/10 SSH CA / PGP / JWT"
SSH="$OUT/ssh"
FIRST_SAN="$(echo "$SANS" | cut -d, -f1)"
ssh-keygen -q -t ed25519 -N "" -C "simpleauth-ssh-ca" -f "$SSH/ssh-ca"
ssh-keygen -q -t ed25519 -N "" -C "host:$FIRST_SAN" -f "$SSH/host-key"
ssh-keygen -q -s "$SSH/ssh-ca" -I "host-$FIRST_SAN" -h -n "$FIRST_SAN,localhost" -V -5m:+365d "$SSH/host-key.pub"
ssh-keygen -q -t ed25519 -N "" -C "user:$OWNER" -f "$SSH/user-key"
ssh-keygen -q -s "$SSH/ssh-ca" -I "user" -n "blacktest" -V -5m:+90d "$SSH/user-key.pub"

export GNUPGHOME="$PWD/$OUT/pgp/gnupg"
mkdir -p "$GNUPGHOME"; chmod 700 "$GNUPGHOME"
gpg --batch --pinentry-mode loopback --passphrase "" \
  --quick-generate-key "$OWNER <$MAIL>" ed25519 sign 2y >/dev/null 2>&1
gpg --armor --export "$MAIL" > "$OUT/pgp/public.asc" 2>/dev/null || true
gpg --batch --pinentry-mode loopback --passphrase "" --armor --export-secret-keys "$MAIL" > "$OUT/pgp/private.asc" 2>/dev/null || true

openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$OUT/jwt/rsa-private.pem" 2>/dev/null
openssl rsa -in "$OUT/jwt/rsa-private.pem" -pubout -out "$OUT/jwt/rsa-public.pem" 2>/dev/null
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$OUT/jwt/ec-private.pem" 2>/dev/null
openssl ec -in "$OUT/jwt/ec-private.pem" -pubout -out "$OUT/jwt/ec-public.pem" 2>/dev/null

echo "==> 自检"
for c in $(find "$OUT" -name "*.crt" | sort); do
  printf "%-42s " "${c#$OUT/}"
  openssl x509 -in "$c" -noout -subject -enddate 2>/dev/null | tr '\n' ' '
  echo
done
openssl verify -CAfile "$OUT/ca/root-ca.crt" -untrusted "$OUT/ca/intermediate.crt" \
  "$OUT/server/server.crt" "$OUT/client/client.crt" "$OUT/codesign/codesign.crt" \
  "$OUT/email/smime.crt" "$OUT/document/doc-sign.crt" "$OUT/tsa/tsa.crt" "$OUT/iot/device-0001.crt"
echo
echo "完成。产物在 $(pwd)/$OUT"
echo "服务器 SAN：$(openssl x509 -in "$OUT/server/server.crt" -noout -ext subjectAltName | tail -1 | xargs)"
