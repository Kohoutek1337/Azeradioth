fn main() {
    #[cfg(windows)]
    {
        println!("cargo:rerun-if-changed=app.rc");
        println!("cargo:rerun-if-changed=app.manifest");
        println!("cargo:rerun-if-changed=icon_idle.ico");
        let _ = embed_resource::compile("app.rc", embed_resource::NONE);
    }
}
