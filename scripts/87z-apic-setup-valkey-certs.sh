#!/bin/bash

if [ $# -ne 2 ]; then
  echo "Error: Missing required information. Please provide both the namespace and secret name."
  echo "Usage: $0 <args1> <args2>"
  exit 1
fi

NAMESPACE=${1}
SECRET_NAME=${2}

mkdir -p certs
cd certs

# Generate CA key and certificate
openssl genrsa -out ca.key 2048
openssl req -x509 -new -nodes -key ca.key -sha256 -days 365 -out ca.crt -subj "/CN=ValkeyCA"

# Generate server key
openssl genrsa -out tls.key 2048

# Generate certificate signing request
openssl req -new -key tls.key -out tls.csr -subj "/CN=valkey.${NAMESPACE}.svc.cluster.local"

# Create config file for SAN
cat > san.cnf <<EOF
[req]
req_extensions = v3_req
distinguished_name = req_distinguished_name

[req_distinguished_name]

[v3_req]
basicConstraints = CA:FALSE
keyUsage = nonRepudiation, digitalSignature, keyEncipherment
subjectAltName = @alt_names

[alt_names]
DNS.1 = valkey.${NAMESPACE}.svc.cluster.local
DNS.2 = valkey.${NAMESPACE}.svc
EOF

# Generate the certificate with SAN
openssl x509 -req -in tls.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out tls.crt -days 365 -sha256 -extfile san.cnf -extensions v3_req

# Create the TLS secrete
echo "Creating TLS secret ${SECRET_NAME} in namespace ${NAMESPACE}"
oc create namespace ${NAMESPACE} --dry-run=client -o yaml | oc apply -f -
oc create secret generic ${SECRET_NAME} \
  --from-file=ca.crt=ca.crt \
  --from-file=tls.crt=tls.crt \
  --from-file=tls.key=tls.key \
  -n ${NAMESPACE}

echo "Secret ${SECRET_NAME} created in namespace ${NAMESPACE}"

cd ..
rm -r certs