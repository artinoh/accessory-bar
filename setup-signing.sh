set -eu
umask 077
name=$1

if /usr/bin/security find-certificate -c "$name" >/dev/null 2>&1; then
    echo "Keeping the existing $name certificate."
    exit 0
fi

dir=$(/usr/bin/mktemp -d)
trap 'rm -f "$dir/openssl.cnf" "$dir/key.pem" "$dir/cert.pem" "$dir/identity.p12"; rmdir "$dir"' EXIT
password=$(/usr/bin/openssl rand -hex 32)
printf '[req]\ndistinguished_name=subject\n[subject]\n' > "$dir/openssl.cnf"
printf '%s\n' "$password" | /usr/bin/openssl req -newkey rsa:3072 -x509 -sha256 -days 3650 \
    -config "$dir/openssl.cnf" -subj "/CN=$name" -addext basicConstraints=critical,CA:FALSE \
    -addext keyUsage=critical,digitalSignature -addext extendedKeyUsage=critical,codeSigning \
    -passout stdin -keyout "$dir/key.pem" -out "$dir/cert.pem"
printf '%s\n%s\n' "$password" "$password" | /usr/bin/openssl pkcs12 -export -name "$name" \
    -passin stdin -passout stdin -inkey "$dir/key.pem" -in "$dir/cert.pem" -out "$dir/identity.p12"
/usr/bin/security import "$dir/identity.p12" -f pkcs12 -P "$password" -x -T /usr/bin/codesign
