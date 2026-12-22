import io
p = 'C:/Users/gonzalo/Documents/GitHub/lumen-mvm/src/serve.rs'
t = io.open(p, encoding='utf-8').read()

# 1) declarar memory_off junto a memory_header
a = "    let mut memory_header = false;"
assert t.count(a) == 1
t = t.replace(a, "    let mut memory_header = false;\n    let mut memory_off = false;        // X-Lumen-Memory: 0 -> el cliente pide NO memoria (gana al rol free)\n    let mut rag_scope_hdr = String::new(); // X-Lumen-Rag-Scope: scope de RAG solo para esta peticion", 1)

# 2) parsear cabeceras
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

# 3) memory_mode: el off explicito gana
a3 = """    let memory_mode = auth.role == Role::Free
        || memory_header"""
assert t.count(a3) == 1
t = t.replace(a3, """    let memory_mode = !memory_off && (auth.role == Role::Free
        || memory_header""", 1)
# cerrar el parentesis: buscar la linea que termina la condicion
a4 = """        || model == "lumen-ds-memory-plus";
    // Modo EXPERIMENTAL `lumen-ds-memory-plus`"""
assert t.count(a4) == 1
t = t.replace(a4, """        || model == "lumen-ds-memory-plus");
    // Modo EXPERIMENTAL `lumen-ds-memory-plus`""", 1)

io.open(p, 'w', encoding='utf-8', newline='').write(t)
print('serve.rs: memory_off + rag_scope_hdr parseados')
