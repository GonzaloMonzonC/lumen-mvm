import io
p = 'C:/Users/gonzalo/Documents/GitHub/lumen-mvm/src/serve.rs'
t = io.open(p, encoding='utf-8').read()
orig = t

# ── 1) declarar en handle_conn (junto a memory_header)
a = "    let mut memory_header = false;"
assert t.count(a) == 1
t = t.replace(a, a + """
    let mut memory_off = false;        // X-Lumen-Memory: 0 -> el cliente pide NO memoria (gana al rol free)
    let mut rag_scope_hdr = String::new(); // X-Lumen-Rag-Scope: scope de RAG solo para esta peticion""", 1)

# ── 2) parseo de cabeceras
a2 = """            memory_header = matches!(v.as_str(), "1" | "true" | "yes" | "on");"""
assert t.count(a2) == 1
t = t.replace(a2, """            memory_header = matches!(v.as_str(), "1" | "true" | "yes" | "on");
            memory_off = matches!(v.as_str(), "0" | "false" | "no" | "off");
        } else if lower.starts_with("x-lumen-rag-scope:") {
            rag_scope_hdr = t
                .splitn(2, ':')
                .nth(1)
                .unwrap_or("")
                .trim()
                .chars()
                .take(200)
                .collect();""", 1)

# ── 3) firma handle_chat (+2 params)
a3 = """    memory_header: bool,
    auth: &Auth,
    mut stream_sock: Option<&mut TcpStream>,
) -> (u16, &'static str, String) {"""
assert t.count(a3) == 1
t = t.replace(a3, """    memory_header: bool,
    memory_off: bool,
    rag_scope_hdr: &str,
    auth: &Auth,
    mut stream_sock: Option<&mut TcpStream>,
) -> (u16, &'static str, String) {""", 1)

# ── 4) llamada
a4 = """                &session,
                memory_header,
                &auth,
                Some(&mut w),
            );"""
assert t.count(a4) == 1
t = t.replace(a4, """                &session,
                memory_header,
                memory_off,
                &rag_scope_hdr,
                &auth,
                Some(&mut w),
            );""", 1)

# ── 5) memory_mode: el off gana
a5 = """    let memory_mode = auth.role == Role::Free
        || memory_header"""
assert t.count(a5) == 1
t = t.replace(a5, """    let memory_mode = !memory_off && (auth.role == Role::Free
        || memory_header""", 1)
a6 = """        || model == "lumen-ds-memory-plus";
    // Modo EXPERIMENTAL `lumen-ds-memory-plus`"""
assert t.count(a6) == 1
t = t.replace(a6, """        || model == "lumen-ds-memory-plus");
    // Modo EXPERIMENTAL `lumen-ds-memory-plus`""", 1)

# ── 6) memory_apply: param scope_hdr
a7 = """fn memory_apply(
    host: &Arc<Mutex<MemoryHost>>,
    msgs: &[J],
    client: &str,
    session: &str,
    expandir: bool,
) -> (Vec<J>, MemoryInfo) {"""
assert t.count(a7) == 1
t = t.replace(a7, """fn memory_apply(
    host: &Arc<Mutex<MemoryHost>>,
    msgs: &[J],
    client: &str,
    session: &str,
    expandir: bool,
    scope_hdr: &str,
) -> (Vec<J>, MemoryInfo) {""", 1)

a8 = "    let scope = rag_scope(host);"
assert t.count(a8) == 1
t = t.replace(a8, "    let scope = if scope_hdr.trim().is_empty() { rag_scope(host) } else { norm_scope(scope_hdr) };", 1)

a9 = "        let (merged, info) = memory_apply(host, &msgs_vec, client, session, expandir);"
assert t.count(a9) == 1
t = t.replace(a9, "        let (merged, info) = memory_apply(host, &msgs_vec, client, session, expandir, rag_scope_hdr);", 1)

# ── 7) norm_scope antes de rag_scope
a10 = "fn rag_scope(host: &Arc<Mutex<MemoryHost>>) -> String {"
assert t.count(a10) == 1
t = t.replace(a10, """/// Normaliza un scope recibido por cabecera con el mismo dialecto que `rag_scope`.
fn norm_scope(t: &str) -> String {
    let t = t.trim();
    if t.is_empty() { return String::new(); }
    if t == "-" || t.eq_ignore_ascii_case("off") || t.eq_ignore_ascii_case("none") {
        return "-".to_string();
    }
    t.split(|c| c == ',' || c == ';' || c == '|')
        .map(|s| s.trim())
        .filter(|s| !s.is_empty())
        .collect::<Vec<_>>()
        .join("|")
}

fn rag_scope(host: &Arc<Mutex<MemoryHost>>) -> String {""", 1)

io.open(p, 'w', encoding='utf-8', newline='').write(t)
print('serve.rs parcheado: memory_off + rag_scope_hdr (todos los puntos), escrito =', t != orig)
