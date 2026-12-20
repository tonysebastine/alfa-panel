//! ALFA-PANEL's initial post-quantum TLS capability proof.
//!
//! This crate is deliberately not wired into the existing Go services. It proves
//! that the pinned Rust TLS provider can negotiate the expected hybrid group.
//! Production integration requires separate review of mTLS identity, certificate
//! signature algorithms, key rotation, downgrade policy and every network leg.

/// The hybrid TLS 1.3 key-exchange group required by the initial ALFA baseline.
pub const REQUIRED_HYBRID_GROUP: &str = "X25519MLKEM768";

/// Returns true only when rustls reports the required hybrid key-exchange group.
pub fn is_required_hybrid_group(group_name: &str) -> bool {
    group_name == REQUIRED_HYBRID_GROUP
}

#[cfg(test)]
mod tests {
    use super::*;
    use rcgen::{CertifiedKey, generate_simple_self_signed};
    use rustls::{
        ClientConfig, ClientConnection, RootCertStore, ServerConfig, ServerConnection, StreamOwned,
        pki_types::{PrivateKeyDer, PrivatePkcs8KeyDer, ServerName},
    };
    use std::{
        io::{Read, Write},
        net::{TcpListener, TcpStream},
        sync::Arc,
        thread,
    };

    #[test]
    fn tls13_handshake_negotiates_hybrid_mlkem768() {
        let provider = Arc::new(rustls::crypto::aws_lc_rs::default_provider());

        // The certificate is intentionally classical in this proof. This test
        // verifies key exchange only, not post-quantum certificate signatures.
        let CertifiedKey { cert, signing_key } =
            generate_simple_self_signed(vec!["localhost".to_owned()])
                .expect("generate ephemeral test certificate");

        let mut roots = RootCertStore::empty();
        roots
            .add(cert.der().clone())
            .expect("trust test certificate");

        let server_key =
            PrivateKeyDer::Pkcs8(PrivatePkcs8KeyDer::from(signing_key.serialize_der()));
        let server_config = ServerConfig::builder_with_provider(provider.clone())
            .with_protocol_versions(&[&rustls::version::TLS13])
            .expect("TLS 1.3 provider support")
            .with_no_client_auth()
            .with_single_cert(vec![cert.der().clone()], server_key)
            .expect("build TLS server config");

        let client_config = ClientConfig::builder_with_provider(provider)
            .with_protocol_versions(&[&rustls::version::TLS13])
            .expect("TLS 1.3 provider support")
            .with_root_certificates(roots)
            .with_no_client_auth();

        let listener = TcpListener::bind("127.0.0.1:0").expect("bind local test listener");
        let address = listener.local_addr().expect("read local listener address");
        let server = thread::spawn(move || {
            let (socket, _) = listener.accept().expect("accept TLS client");
            let connection =
                ServerConnection::new(Arc::new(server_config)).expect("create TLS server");
            let mut stream = StreamOwned::new(connection, socket);
            let mut request = [0_u8; 4];
            stream.read_exact(&mut request).expect("read TLS payload");
            stream.write_all(&request).expect("write TLS response");
            stream.flush().expect("flush TLS response");
        });

        let socket = TcpStream::connect(address).expect("connect TLS client");
        let server_name = ServerName::try_from("localhost").expect("valid test server name");
        let connection =
            ClientConnection::new(Arc::new(client_config), server_name).expect("create TLS client");
        let mut stream = StreamOwned::new(connection, socket);

        stream.write_all(b"ping").expect("write TLS request");
        stream.flush().expect("flush TLS request");
        let mut response = [0_u8; 4];
        stream.read_exact(&mut response).expect("read TLS response");
        assert_eq!(&response, b"ping");

        let negotiated = stream
            .conn
            .negotiated_key_exchange_group()
            .expect("TLS handshake must report a key-exchange group");
        let negotiated_name = format!("{:?}", negotiated.name());
        assert!(
            is_required_hybrid_group(&negotiated_name),
            "expected {REQUIRED_HYBRID_GROUP}, negotiated {negotiated_name}"
        );

        server.join().expect("TLS server thread completed");
    }

    #[test]
    fn classical_only_group_is_not_accepted_as_hybrid() {
        assert!(!is_required_hybrid_group("X25519"));
        assert!(!is_required_hybrid_group("SECP384R1"));
        assert!(is_required_hybrid_group(REQUIRED_HYBRID_GROUP));
    }
}
