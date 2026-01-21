// Generate X25519 keypairs for server and client
use x25519_dalek::{EphemeralSecret, PublicKey};
use rand::RngCore;
use blake2::{Blake2s, Digest};

fn main() {
    println!("=== VPN Keypair Generator ===\n");
    
    // Generate server keypair
    let server_secret = EphemeralSecret::random_from_rng(&mut rand::thread_rng());
    let server_public = PublicKey::from(&server_secret);
    
    // Generate client keypair
    let client_secret = EphemeralSecret::random_from_rng(&mut rand::thread_rng());
    let client_public = PublicKey::from(&client_secret);
    
    println!("SERVER:");
    println!("  Private Key: {}", hex::encode(server_secret.as_bytes()));
    println!("  Public Key:  {}", hex::encode(server_public.as_bytes()));
    
    println!("\nCLIENT:");
    println!("  Private Key: {}", hex::encode(client_secret.as_bytes()));
    println!("  Public Key:  {}", hex::encode(client_public.as_bytes()));
    
    println!("\n=== Configuration ===");
    println!("For your VPN, use:");
    println!("  SERVER_PUBLIC_KEY = \"{}\"", hex::encode(server_public.as_bytes()));
    println!("  CLIENT_PRIVATE_KEY = \"{}\"", hex::encode(client_secret.as_bytes()));
}
