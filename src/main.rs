//! lumen-mvm — runner mínimo de M-Light (MVM Rust) contra una PDB SQLite.
//!
//! Nodo reducido (NAS DS216se / edge / mini-PC): SIN Python, SIN HTTP,
//! SIN tokio. Solo el MVM + SQLite bundled. En Linux se compila static
//! (musl) para no depender de la libc del DSM.
//!
//! Uso:
//!   lumen-mvm -p mini-pdb.db -e 'W $G(^SYS("NODO")),!'    # one-shot
//!   lumen-mvm -p mini-pdb.db -r routines/                 # REPL interactivo
//!
//! REPL: :q salir · :mem pico RSS · :info namespaces · :routines · :help
//! La salida de M va a stdout; banner/prompt/diagnóstico a stderr (pipeable).

mod net;
mod relay;
mod serve;
mod time_shim;

use lumen_mlight::{Compiler, Execution, Host, MemoryHost, Subscript, Value, Vm, VM_VERSION};
use std::collections::BTreeMap;
use std::io::{BufRead, IsTerminal, Write};
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::Instant;

const DEFAULT_GAS: u64 = 500_000;
const MAX_SLICES: usize = 10_000;

/// Cuerpo de la ayuda. La cabecera NO va aquí: la pone `usage()`, que lee la
/// versión de Cargo.toml. Antes la versión estaba escrita a mano en este texto
/// y decía v0.2.0 con el binario en 0.3.x: la ayuda mentía sobre sí misma.
const USAGE_BODY: &str = "\
USO:
  lumen-mvm [opciones] [fichero.m]

OPCIONES:
  -p, --pdb <fichero>     PDB SQLite. Por defecto: mini-pdb.db (cwd o junto al binario).
  -r, --routines <dir>    Rutinas *.m. Por defecto: routines/ (cwd o junto al binario). Repetible.
  -e, --exec <código M>   Ejecuta UNA vez y sale.
      --gas <n>           Gas por rebanada (por defecto 500000).
      --mem, -mem         Imprime el pico RSS al terminar.
      --jit               JIT experimental M->Rust (desactivado por defecto).
      --chat [slug]      Consola conversacional; slug = arrancar como ese agente (/ag /nuevo /voz).
      --lumen            Alias de --chat.
      --cron             Cron interno residente: ejecuta los jobs de ^CRON cada tick (~30 s).
      --cron-once        Ejecuta los jobs ^CRON vencidos UNA vez y sale (para cron externo).
      --serve             Servidor LLM OpenAI-compatible (task_206). Gateway free-only.
      --port <n>          Puerto del servidor (def. 8140).
      --bind <addr>       Interfaz del servidor (def. 127.0.0.1).
  -h, --help, -?, /?      Esta ayuda.

EJEMPLOS:
  lumen-mvm -p mini-pdb.db -e 'W $G(^POLI(\"FRASE\")),!'
  lumen-mvm -p mini-pdb.db -r routines/ --mem
";

/// Ayuda completa, con la versión tomada de Cargo.toml (una sola verdad).
fn usage() -> String {
    format!(
        "lumen-mvm — LUMEN · consola MVM (M-Light) mínima sin Python (v{})\n\n{}",
        env!("CARGO_PKG_VERSION"),
        USAGE_BODY
    )
}

const HELP: &str = "\
COMANDOS DEL REPL:
  :help       esta ayuda (? o :? también)
  :q :quit    salir
  :mem        pico RSS del proceso (VmHWM / PeakWorkingSet)
  :info       filas y namespaces cargados en el host
  :routines   rutinas cargadas
  :r NOMBRE   ficha de una rutina (sus primeras líneas)
  :usuario    quién usa este nodo (el nombre que el chat recuerda) · :usuario borra lo olvida
  :vars       variables locales actuales (persisten entre líneas)
  :save NOM   guarda ^EDIT(NOM) en routines/NOM.m y recarga (editor %E; también /m :save NOM)
  <código M>  se compila y ejecuta contra el host persistente

EJEMPLOS M:
  D ^%G                  (menú: %SS, %GD, %GL, %GS, %E, %DS, %DM, %AG, %NA, %AV)
  D ^%AG                 (agentes: este nodo + ecosistema · refrescar: D ^%AG(\"R\"))
  D ^%NA(\"vigia\",\"vigila la salud del nodo\")   (crear agente nativo, identidad via %MR)
  D ^%AV(\"porto\",\"hola desde el nodo\")         (voz prestada: hablar con otra MVM)
  W $G(^SYS(\"NODO\")),!
  D SALUDO^NAS · D HB^NAS · D RESUMEN^NAS
";

// ── ^SYSINFO: introspección para las utilidades M (estilo MSM) ────────
//
// El host siembra ^SYSINFO **solo en memoria** (no toca SQLite) con lo que
// únicamente él sabe: namespaces+filas, rutinas y su fuente, nodo, versión,
// pico RSS, arranque. Las utilidades M (%SS/%GD/%GL/%GS) leen de aquí →
// portables tal cual a la MVM Light y a la MVM grande (allí lo sembrará su host).

const SYSINFO_MANAGED: [&str; 10] = [
    "nodo", "version", "pdb", "arranque", "pico_mb", "filas", "ns", "rtn", "fuente", "routines_dir",
];

/// Espejo de `HOROLOG_UNIX_EPOCH_DAYS` de lumen-m-light (vm.rs): días entre
/// 1840-01-01 y 1970-01-01 — para formatear $H idéntico al VM.
const HOROLOG_UNIX_EPOCH_DAYS: u64 = 47117;

/// $H (formato "días,segundos") con la misma fórmula que el VM.
fn horolog_now() -> String {
    let secs = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    format!("{},{}", HOROLOG_UNIX_EPOCH_DAYS + secs / 86_400, secs % 86_400)
}

/// $H del ARRANQUE DE LA MÁQUINA, no de este proceso.
///
/// Antes cada invocación del CLI reescribía `^SYSINFO("arranque")` con su propio
/// instante de arranque; como `%SS` es un proceso efímero, `HORA − arranque`
/// salía SIEMPRE 0 s — un dato falso que parecía correcto. Ahora se deriva del
/// uptime real de la máquina (`boot_s` de sys:top, leído de /proc/uptime en
/// Linux y GetTickCount64 en Windows): `HORA − arranque` = tiempo encendida.
/// Si el host no puede medirlo, se cae a la hora actual — y entonces el diff
/// vuelve a ser ~0, que es honesto: no hay dato.
fn arranque_horolog() -> String {
    let boot_s = lumen_mlight::host::sys_top()
        .split(';')
        .filter_map(|p| p.split_once('='))
        .find(|(k, _)| k.trim() == "boot_s")
        .and_then(|(_, v)| v.trim().parse::<u64>().ok());
    match boot_s {
        Some(up) => {
            let now = std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map(|d| d.as_secs())
                .unwrap_or(0);
            let boot = now.saturating_sub(up);
            format!("{},{}", HOROLOG_UNIX_EPOCH_DAYS + boot / 86_400, boot % 86_400)
        }
        None => horolog_now(),
    }
}

fn sub_str(s: &Subscript) -> String {
    match s {
        Subscript::String(x) => x.clone(),
        Subscript::Number(n) => format!("{n}"),
    }
}

/// F2b: aplica `^CONFIG("http_allow")` → env `LUMEN_HTTP_ALLOW` (allowlist del
/// guard SSRF del device http). El env manda si ya está puesta; si no, se
/// refresca en cada comando (config en caliente en el REPL).
fn sync_http_allow(host: &MemoryHost) {
    if std::env::var("LUMEN_HTTP_ALLOW")
        .map(|v| !v.trim().is_empty())
        .unwrap_or(false)
    {
        return;
    }
    let subs = vec![Subscript::String("http_allow".to_string())];
    if let Ok(Some(v)) = host.get("CONFIG", &subs) {
        let allow = v.as_string();
        if !allow.trim().is_empty() {
            std::env::set_var("LUMEN_HTTP_ALLOW", allow.trim());
        }
    }
}

/// F4.2: aplica ^CONFIG → env de las FUENTES LLM (solo si el env está vacío):
/// `llm_key_openrouter`/`llm_key_deepseek` → *_API_KEY, `tom_worker_url` →
/// TOM_WORKER_URL, `ddp_hmac_key` → DDP_HMAC_KEY. Mismo patrón que
/// sync_http_allow: cubre CLI, runner --cron y serve sin exports de shell.
fn sync_prov_env(host: &MemoryHost) {
    let pares: [(&str, &str); 6] = [
        ("llm_key_openrouter", "OPENROUTER_API_KEY"),
        ("llm_key_deepseek", "DEEPSEEK_API_KEY"),
        ("tom_worker_url", "TOM_WORKER_URL"),
        ("ddp_hmac_key", "DDP_HMAC_KEY"),
        // Puerta del CÍRCULO (24-sep-2026): el nodo puede apuntar su cadena a OTRO nodo
        // (el hub) en vez de ir directo al proveedor, y exigir tokens por persona.
        //   S ^CONFIG("llm_tokens")="juan:tok-abc,maria:tok-xyz"       (lo que exige el hub)
        //   S ^CONFIG("llm_url_openrouter")="http://HUB:8140/v1/chat/completions"
        // Así la clave real vive SOLO en el nodo-puerta y no viaja a ningún cliente.
        ("llm_tokens", "LUMEN_LLM_TOKENS"),
        ("llm_url_openrouter", "LLM_URL_OPENROUTER"),
    ];
    // PRIORIDAD INVERTIDA (24-sep-2026, decisión de Gonzalo: «lo que configuras debe mandar»).
    // La PDB del nodo MANDA; el entorno solo rellena si la PDB está vacía. Antes era al revés y
    // producía el fallo más confuso posible: el usuario guardaba su clave en su nodo (opción 7)
    // y una variable vieja del sistema la tapaba EN SILENCIO → «401 con una clave correcta».
    // Válvula de escape para forzar el entorno a propósito: LUMEN_ENV_WINS=1.
    let env_wins = std::env::var("LUMEN_ENV_WINS")
        .map(|v| v.trim() == "1" || v.trim().eq_ignore_ascii_case("true"))
        .unwrap_or(false);
    for (sub, env_name) in pares {
        let en_env = std::env::var(env_name)
            .map(|v| !v.trim().is_empty())
            .unwrap_or(false);
        let subs = vec![Subscript::String(sub.to_string())];
        let en_pdb = host
            .get("CONFIG", &subs)
            .ok()
            .flatten()
            .map(|v| v.as_string().trim().to_string())
            .filter(|v| !v.is_empty());
        match en_pdb {
            Some(val) if !env_wins => {
                if en_env
                    && !AVISO_PDB_MANDA.swap(true, std::sync::atomic::Ordering::Relaxed)
                {
                    eprintln!("[nodo] ^CONFIG({sub}) manda sobre {env_name} del entorno");
                }
                std::env::set_var(env_name, val);
            }
            Some(_) => {
                eprintln!("[nodo] {env_name} del entorno manda (LUMEN_ENV_WINS=1)");
            }
            None => {} // sin valor en el nodo: se usa el del entorno si lo hay
        }
    }
}

fn nombre_de_la_maquina() -> String {
    // Sin dependencias: COMPUTERNAME en Windows, HOSTNAME en Linux/macOS.
    for v in ["COMPUTERNAME", "HOSTNAME"] {
        if let Ok(s) = std::env::var(v) {
            let s = s.trim().to_string();
            if !s.is_empty() {
                return s;
            }
        }
    }
    "nodo-sin-nombre".to_string()
}

/// El aviso de precedencia se da UNA vez por proceso. Antes se imprimia en cada llamada al LLM
/// (3-4 veces por respuesta en el chat) y ensuciaba la conversacion — visto 24-sep-2026.
static AVISO_PDB_MANDA: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

/// 04-oct-2026 (VISION-Y-CONTROL): Ctrl+C durante el «piensa…». El spinner
/// escucha stdin; si ve ETX ($C(3)), pone este flag. El bucle de resume de
/// run_command lo mira y corta: cancela el future del LLM y sale del comando.
/// Es la señal SIGINT de LUMEN OS (el `<INRPT>`/ZQ del MSM).
static CTRL_C: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

fn si_key(subs: &[&str]) -> (String, Vec<Subscript>) {
    (
        "SYSINFO".to_string(),
        subs.iter().map(|s| Subscript::String((*s).to_string())).collect(),
    )
}

fn si_put(host: &mut MemoryHost, subs: &[&str], value: String) {
    host.values.insert(si_key(subs), Value::cadena(value));
}

fn seed_sysinfo(host: &mut MemoryHost, cfg: &Config, arranque: &str) {
    // `pico_mb` es del NODO, no de esta invocación: se lee ANTES de la purga y
    // se conserva el MÁXIMO histórico. Si cada arranque sobrescribe con su
    // propio pico, el %SS (proceso efímero) informa de su propio peso con la
    // etiqueta de «pico del nodo» — un dato falso que parece correcto.
    let pico_antes = host
        .get("SYSINFO", &[Subscript::String("pico_mb".to_string())])
        .ok()
        .flatten()
        .map(|v| v.as_string())
        .and_then(|s| s.split_whitespace().next().and_then(|x| x.parse::<f64>().ok()))
        .unwrap_or(0.0);
    // 1) Purga solo las claves gestionadas (respeta escrituras ajenas).
    host.values.retain(|(ns, subs), _| {
        if ns != "SYSINFO" {
            return true;
        }
        match subs.first() {
            None => true,
            Some(s) => !SYSINFO_MANAGED.iter().any(|m| *m == sub_str(s)),
        }
    });
    // 2) Datos del nodo (lectura vía host.get: cubre store LMDB y mapa RAM).
    // Nombre del nodo, por orden de autoridad: ^CONFIG("nombre_nodo") (lo que TU configuras)
    // > ^SYS("NODO") (identidad que la maquina ya traia) > hostname real de la maquina.
    // ⚠️ Antes solo se miraba ^SYS("NODO"), y como la SEMILLA trae la identidad de la maquina
    // donde se creo, todo nodo nuevo nacia creyendose otro: el nodo Windows de Gonzalo decia
    // "NAS02 (DS216se)" (cazado el 24-sep-2026). Un nodo nuevo debe saber QUIEN es: se llama
    // como su maquina, y si quieres otro nombre, se lo pones en ^CONFIG("nombre_nodo").
    let nodo = host
        .get("CONFIG", &[Subscript::String("nombre_nodo".to_string())])
        .ok()
        .flatten()
        .map(|v| v.as_string())
        .filter(|s| !s.trim().is_empty())
        .or_else(|| {
            host.get("SYS", &[Subscript::String("NODO".to_string())])
                .ok()
                .flatten()
                .map(|v| v.as_string())
                .filter(|s| !s.trim().is_empty())
        })
        .unwrap_or_else(nombre_de_la_maquina);
    si_put(host, &["nodo"], nodo);
    si_put(
        host,
        &["routines_dir"],
        cfg.routines
            .first()
            .map(|p| p.display().to_string())
            .unwrap_or_default(),
    );
    si_put(
        host,
        &["version"],
        format!("LUMEN M-Light {} · lumen-mvm {}", VM_VERSION, env!("CARGO_PKG_VERSION")),
    );
    si_put(
        host,
        &["pdb"],
        cfg.pdb.clone().unwrap_or_else(|| "— (RAM)".to_string()),
    );
    si_put(host, &["arranque"], arranque.to_string());
    let pico_mb = match peak_rss_mb() {
        Some(m) if m > pico_antes => Some(m),
        _ if pico_antes > 0.0 => Some(pico_antes),
        _ => None,
    };
    si_put(host, &["pico_mb"], fmt_mem(pico_mb));
    // 3) Entradas por namespace (SYSINFO fuera del recuento). Vía entries():
    //    mapa RAM en modo clásico, store en modo LMDB (mismo resultado).
    let mut per: BTreeMap<String, usize> = BTreeMap::new();
    let mut total = 0usize;
    for e in host.entries() {
        if e.ns == "SYSINFO" {
            continue;
        }
        *per.entry(e.ns.clone()).or_default() += 1;
        total += 1;
    }
    si_put(host, &["filas"], total.to_string());
    for (ns, n) in &per {
        si_put(host, &["ns", ns], n.to_string());
    }
    // 4) Rutinas: nº de líneas + fuente (clonado para evitar conflicto de préstamos).
    let rtns: Vec<(String, String)> = host
        .routines
        .iter()
        .map(|(k, v)| (k.clone(), v.clone()))
        .collect();
    for (name, src) in &rtns {
        si_put(host, &["rtn", name], src.lines().count().to_string());
        for (i, line) in src.lines().enumerate() {
            si_put(host, &["fuente", name, &(i + 1).to_string()], line.to_string());
        }
    }
}

struct Config {
    pdb: Option<String>,
    /// Abre la base en solo lectura (MDB_RDONLY): nada puede escribirla.
    ro: bool,
    routines: Vec<PathBuf>,
    exec: Option<String>,
    gas: u64,
    mem: bool,
    chat: bool,
    chat_agent: Option<String>,
    cron: bool,
    cron_once: bool,
    /// task_206: servidor LLM OpenAI-compatible (gateway, free-only hasta F2).
    serve: bool,
    /// 26-dic-2026: `--serve` SIN gateway (solo rutas dinamicas ADR-008 + /health).
    /// Para un nodo de datos (p.ej. el de inmo): no expone /v1/* ni /mcp, asi que
    /// no hay gateway que proteger y puede escuchar en LAN sin token (ADR-002
    /// habla del gateway, no de las rutas).
    solo_rutas: bool,
    /// Reimporta los `.m` del directorio a `^RUTINAS` y sale. Sirve para
    /// actualizar rutinas sin tocar la PDB a mano ni reiniciar nada.
    recargar_rutinas: bool,
    port: u16,
    bind: String,
}

fn parse_args() -> Result<(Config, Option<PathBuf>), String> {
    let mut cfg = Config {
        pdb: None,
        ro: false,
        routines: Vec::new(),
        exec: None,
        gas: DEFAULT_GAS,
        mem: false,
        chat: false,
        chat_agent: None,
        cron: false,
        cron_once: false,
        serve: false,
        solo_rutas: false,
        recargar_rutinas: false,
        port: 8140,
        bind: "127.0.0.1".to_string(),
    };
    let mut file: Option<PathBuf> = None;
    let mut args = std::env::args().skip(1).peekable();
    while let Some(a) = args.next() {
        match a.as_str() {
            "-h" | "--help" | "-?" | "/?" | "/h" | "help" => {
                print!("{}", usage());
                std::process::exit(0);
            }
            "-p" | "--pdb" => cfg.pdb = Some(args.next().ok_or("-p requiere ruta")?),
            // Solo lectura: sandbox y auditoria entre nodos.
            "--ro" | "--solo-lectura" => cfg.ro = true,
            "-r" | "--routines" => cfg
                .routines
                .push(PathBuf::from(args.next().ok_or("-r requiere directorio")?)),
            "-e" | "--exec" => cfg.exec = Some(args.next().ok_or("-e requiere código M")?),
            "--gas" => {
                cfg.gas = args
                    .next()
                    .ok_or("--gas requiere número")?
                    .parse()
                    .map_err(|_| "--gas no es un número")?
            }
            "--mem" | "-mem" => cfg.mem = true,
            "--cron" => cfg.cron = true,
            "--cron-once" => {
                cfg.cron = true;
                cfg.cron_once = true;
            }
            // task_206: servidor LLM OpenAI-compatible (gateway; free-only hasta F2).
            "--serve" => cfg.serve = true,
            // 26-dic-2026: nodo de datos (sin gateway LLM). Ver Config::solo_rutas.
            "--solo-rutas" => cfg.solo_rutas = true,
            // Reimporta los .m del directorio a ^RUTINAS y sale (sin tocar la PDB a mano).
            "--recargar-rutinas" | "--reload-routines" => cfg.recargar_rutinas = true,
            "--port" => {
                cfg.port = args
                    .next()
                    .ok_or("--port requiere número")?
                    .parse()
                    .map_err(|_| "--port no es un número")?
            }
            "--bind" => cfg.bind = args.next().ok_or("--bind requiere dirección")?,
            "--chat" | "--lumen" => {
                cfg.chat = true;
                // F5b: --chat [slug] — arranca ya en modo agente (p.ej. --chat vigia)
                if let Some(next) = args.peek() {
                    let lc = next.to_lowercase();
                    if slug_ok(&lc) {
                        args.next();
                        cfg.chat_agent = Some(lc);
                    }
                }
            }
            other if other.starts_with("--chat=") || other.starts_with("--lumen=") => {
                let slug = other
                    .split_once('=')
                    .map(|(_, s)| s.to_lowercase())
                    .unwrap_or_default();
                if slug_ok(&slug) {
                    cfg.chat = true;
                    cfg.chat_agent = Some(slug);
                } else {
                    return Err(format!("slug inválido en «{other}» · ayuda: lumen-mvm -?"));
                }
            }
            "--jit" => {
                std::env::remove_var("MVM_NO_JIT");
            }
            "--no-jit" => {
                std::env::set_var("MVM_NO_JIT", "1");
            }
            other if other.starts_with('-') && other.len() > 1 => {
                return Err(format!("opción desconocida: {other} · ayuda: lumen-mvm -?"));
            }
            other => {
                if file.is_some() {
                    return Err("solo se admite un fichero .m".into());
                }
                file = Some(PathBuf::from(other));
            }
        }
    }
    apply_defaults(&mut cfg);
    Ok((cfg, file))
}

/// F6: si no se pasó -p/-r, usa mini-pdb.db + routines/ (cwd o junto al binario).
fn apply_defaults(cfg: &mut Config) {
    let exe_dir = std::env::current_exe()
        .ok()
        .and_then(|p| p.parent().map(|d| d.to_path_buf()));
    if cfg.pdb.is_none() {
        let mut cands = vec![PathBuf::from("mini-pdb.db")];
        if let Some(d) = &exe_dir {
            cands.push(d.join("mini-pdb.db"));
        }
        for c in cands {
            if c.exists() {
                eprintln!("· datos por defecto: {} (-p para otros)", c.display());
                cfg.pdb = Some(c.display().to_string());
                break;
            }
        }
    }
    if cfg.routines.is_empty() {
        let mut cands = vec![PathBuf::from("routines")];
        if let Some(d) = &exe_dir {
            cands.push(d.join("routines"));
        }
        for c in cands {
            if c.is_dir() {
                eprintln!("· rutinas por defecto: {} (-r para otras)", c.display());
                cfg.routines.push(c);
                break;
            }
        }
    }
}

fn load_host(cfg: &Config) -> Result<MemoryHost, String> {
    let mut host = match &cfg.pdb {
        Some(p) => {
            // Backend LMDB (20-sep-2026): modo directo (mmap, sin precarga) cuando
            // -p termina en .lmdb o LUMEN_LMDB=1. El resto sigue siendo SQLite.
            let lmdb = std::env::var("LUMEN_LMDB")
                .map(|v| v == "1" || v.eq_ignore_ascii_case("true"))
                .unwrap_or(false)
                || p.ends_with(".lmdb");
            if lmdb {
                // Durabilidad explicita (unificado con el perfil de replicacion):
                //   LUMEN_DURABILIDAD=sync|nosync   (por defecto: sync)
                // 'nosync' desactiva el fsync por commit. Medido en esta NAS:
                // 71 ms/escritura con fsync frente a 0,41 ms sin el (173x).
                // LUMEN_LMDB_NOSYNC se sigue aceptando por compatibilidad.
                let nosync = match std::env::var("LUMEN_DURABILIDAD")
                    .unwrap_or_default()
                    .to_ascii_lowercase()
                    .as_str()
                {
                    "nosync" => true,
                    "sync" => false,
                    _ => std::env::var("LUMEN_LMDB_NOSYNC")
                        .map(|v| v == "1" || v.eq_ignore_ascii_case("true"))
                        .unwrap_or(false),
                };
                eprintln!(
                    "· store LMDB directo (sin precarga): {p} · durabilidad={}",
                    if nosync { "nosync" } else { "sync" }
                );
                if cfg.ro {
                    eprintln!("· store LMDB SOLO LECTURA: {p} (ninguna escritura es posible)");
                    MemoryHost::from_lmdb_ro(p)?
                } else {
                    MemoryHost::from_lmdb_con_durabilidad(p, nosync)?
                }
            } else {
                if cfg.ro {
                    eprintln!("· PDB SOLO LECTURA {p}: se lee todo, no se persiste nada");
                    MemoryHost::from_sqlite_ro(p)?
                } else {
                    MemoryHost::from_sqlite(p)?
                }
            }
        }
        None => MemoryHost::default(),
    };
    // Canonicalización de subíndices (11-dic-2026): un subíndice es un NODO, no
    // un valor con tipo, así que `^X("14")` y `^X(14)` tienen que ser la misma
    // fila. Las escritas por el motor viejo como texto se reescriben aquí una
    // vez; es idempotente (la segunda vez migra 0) y no toca el índice del RAG.
    if !cfg.ro {
        match host.migra_subindices() {
            Ok((0, 0)) => {}
            Ok((m, c)) => eprintln!(
                "[pdb] subindices canonicalizados: {m} migrados, {c} colapsados (eran el mismo nodo)"
            ),
            Err(e) => eprintln!("[pdb] migracion de subindices FALLIDA: {e}"),
        }
    }
    for dir in &cfg.routines {
        load_routines(&mut host, dir)?;
    }
    // Rutinas que viven en la PDB (`^RUTINAS`). Son las que puede generar el
    // propio nodo: el `--serve` y el cron son PROCESOS DISTINTOS y solo
    // comparten la base, no la memoria.
    // Fichero → PDB: los `.m` son la fuente de EDICIÓN, pero NO se vuelcan en
    // cada arranque: en el NAS cada escritura hace `fsync` (123 rutinas ≈ 9 s)
    // y el watchdog llegó a lanzar un duplicado que murió con "Address in use"
    // (medido 7-dic-2026). Se importa SOLO si la PDB no tenía rutinas; para
    // actualizar tras editar un fichero está `--recargar-rutinas`.
    let de_pdb = cargar_rutinas_pdb(&mut host);
    if de_pdb == 0 && !host.routines.is_empty() {
        let n = importar_rutinas_a_pdb(&mut host);
        eprintln!("[{n} rutina(s) de fichero importadas a ^RUTINAS (primera vez)]");
    } else {
        eprintln!(
            "[{} rutina(s): {} de fichero + {} de la PDB]",
            host.routines.len(),
            host.routines.len().saturating_sub(de_pdb),
            de_pdb
        );
    }
    Ok(host)
}

/// Vuelca las rutinas en memoria (venidas de fichero) a `^RUTINAS`.
///
/// Es un *upsert*: sobrescribe lo que haya con el mismo nombre. Así el fichero
/// manda cuando existe, y las rutinas que solo están en la PDB (generadas por el
/// nodo) sobreviven porque nadie las pisa.
pub(crate) fn importar_rutinas_a_pdb(host: &mut MemoryHost) -> usize {
    let pares: Vec<(String, String)> = host
        .routines
        .iter()
        .map(|(k, v)| (k.clone(), v.clone()))
        .collect();
    for (nombre, fuente) in &pares {
        let _ = host.set(
            "RUTINAS",
            &[Subscript::String(nombre.clone())],
            Value::cadena(fuente.clone()),
        );
    }
    pares.len()
}

/// Relee los `.m` de disco y los vuelca a `^RUTINAS`: el FICHERO gana.
///
/// `--recargar-rutinas` no puede limitarse a volcar `host.routines`, porque al
/// arrancar `cargar_rutinas_pdb` sobrescribe en memoria la version del fichero
/// con la de la PDB. Medido el 12-dic-2026 con %DOCTOR: el `.m` ya arreglado no
/// llegaba a la PDB, el flag reescribia la version VIEJA y el nodo seguia dando
/// «unknown label V» aunque el fichero en disco estuviera bien.
pub(crate) fn volcar_ficheros_a_pdb(host: &mut MemoryHost, dirs: &[PathBuf]) -> usize {
    let mut n = 0usize;
    for dir in dirs {
        let Ok(rd) = std::fs::read_dir(dir) else { continue };
        for entry in rd.flatten() {
            let path = entry.path();
            let es_m = path
                .extension()
                .and_then(|s| s.to_str())
                .map(|s| s.eq_ignore_ascii_case("m"))
                .unwrap_or(false);
            if !es_m {
                continue;
            }
            let Some(stem) = path.file_stem().and_then(|s| s.to_str()) else {
                continue;
            };
            let Ok(bytes) = std::fs::read(&path) else { continue };
            // Misma tolerancia que `load_routines`: Latin-1 antes que abortar.
            let src = match String::from_utf8(bytes) {
                Ok(s) => s,
                Err(e) => e.into_bytes().iter().map(|&b| b as char).collect::<String>(),
            };
            let nombre = stem.to_uppercase();
            if host
                .set("RUTINAS", &[Subscript::String(nombre)], Value::cadena(src))
                .is_ok()
            {
                n += 1;
            }
        }
    }
    n
}

/// Carga en memoria las rutinas guardadas en `^RUTINAS(nombre)=fuente`.
pub(crate) fn cargar_rutinas_pdb(host: &mut MemoryHost) -> usize {
    let mut n = 0usize;
    for e in host.entries() {
        if e.ns != "RUTINAS" || e.subs.len() != 1 {
            continue;
        }
        let nombre = sub_str(&e.subs[0]).trim().to_uppercase();
        if nombre.is_empty() {
            continue;
        }
        if let Ok(Some(Value::String(src))) = host.get("RUTINAS", &e.subs) {
            if !src.trim().is_empty() {
                host.add_routine(nombre, src.to_string());
                n += 1;
            }
        }
    }
    n
}

/// Registra **en caliente** una rutina de `^RUTINAS` si aún no está en memoria.
///
/// Devuelve `true` si la rutina existe ya (en memoria o recién cargada). Esto es
/// lo que permite que una rutina creada por otro proceso (cron, MCP) se pueda
/// ejecutar sin reiniciar el nodo.
pub(crate) fn resolver_rutina(host: &mut MemoryHost, nombre: &str) -> bool {
    let n = nombre.trim().to_uppercase();
    if n.is_empty() {
        return false;
    }
    let subs = [Subscript::String(n.clone())];
    if let Ok(Some(Value::String(src))) = host.get("RUTINAS", &subs) {
        if !src.trim().is_empty() {
            // La PDB manda SIEMPRE: si el fichero cambió y se reimportó, esto
            // refresca la copia en memoria sin reiniciar el nodo.
            host.add_routine(n.clone(), src.to_string());
            return true;
        }
    }
    host.routines.contains_key(&n)
}

fn load_routines(host: &mut MemoryHost, dir: &PathBuf) -> Result<(), String> {
    let rd = std::fs::read_dir(dir).map_err(|e| format!("read_dir {}: {e}", dir.display()))?;
    let mut n = 0usize;
    for entry in rd.flatten() {
        let path = entry.path();
        let is_m = path
            .extension()
            .and_then(|s| s.to_str())
            .map(|s| s.eq_ignore_ascii_case("m"))
            .unwrap_or(false);
        if !is_m {
            continue;
        }
        let Some(stem) = path.file_stem().and_then(|s| s.to_str()) else {
            continue;
        };
        let name = stem.to_uppercase();
        // Lectura TOLERANTE a la codificación (2026-10-15): un .m guardado en
        // Latin-1 (editor antiguo, copia de un MSM legacy) hacia `read_to_string`
        // -> "stream did not contain valid UTF-8" -> el `?` ABORTABA EL NODO
        // entero por un solo fichero mal codificado. Peor: los ficheros en
        // Latin-1 NO son raros (Windows-1252 mete 0xE9 en "menú" en cuanto lo
        // edita un editor viejo). Ahora: UTF-8 si se puede (el camino normal),
        // y si no Latin-1 con AVISO — el nodo arranca y esa rutina sigue
        // cargando. Solo un fallo REAL de E/S (permisos, disco) aborta.
        let bytes = std::fs::read(&path)
            .map_err(|e| format!("leer {}: {e}", path.display()))?;
        let src = match String::from_utf8(bytes) {
            Ok(s) => s,
            Err(e) => {
                let bytes = e.into_bytes();
                eprintln!(
                    "[rutina {name}] AVISO: {} NO es UTF-8 valido — se lee como Latin-1 \
                     (recomendado re-guardar en UTF-8)",
                    path.display()
                );
                bytes.iter().map(|&b| b as char).collect::<String>()
            }
        };
        // Coherencia con el BUILD (ISO/paquetes): el motor normaliza los saltos
        // de linea al compilar, asi que no hace falta tocarlos aqui.
        //
        // RUIDO (7-dic-2026): con 585 rutinas esto imprimía 585 líneas al
        // arrancar y sepultaba los mensajes útiles. Ahora solo con LUMEN_VERBOSE=1.
        if std::env::var("LUMEN_VERBOSE").map(|v| v.trim() == "1").unwrap_or(false) {
            eprintln!("[rutina {name} <- {}]", path.display());
        }
        host.add_routine(name, src);
        n += 1;
    }
    eprintln!("[{n} rutina(s) cargada(s) de {}]", dir.display());
    Ok(())
}

struct CmdOutcome {
    exec: Execution,
    output: String,
    error: Option<String>,
    slices: usize,
    /// `true` si el comando paro por agotar las rebanadas (gas): no ha terminado,
    /// lo que se ve es un estado a medias. Hay que decirselo al usuario.
    gas_agotado: bool,
}

fn run_command(host: &mut MemoryHost, carry: &mut VmCarry, source: &str, gas: u64) -> CmdOutcome {
    sync_http_allow(host);
    sync_prov_env(host);
    let program = match Compiler::compile(source) {
        Ok(p) => p,
        Err(e) => {
            return CmdOutcome {
                exec: Execution::Error,
                output: String::new(),
                error: Some(e),
                slices: 0,
                gas_agotado: false,
            }
        }
    };
    let mut vm = Vm::new(program, host);
    // Los locales persisten entre líneas del REPL (semántica de proceso MUMPS).
    std::mem::swap(&mut vm.state.vars, &mut carry.vars);
    if let Some(r) = carry.rng {
        vm.state.rng_state = r;
    }
    let mut exec = vm.run_slice(gas);
    let mut slices = 1usize;
    // Devices asíncronos ($DEVICE("llm:call")…): el primer slice devuelve
    // Yielded y hay que re-slicear hasta que el future complete. Antes era un
    // bucle rápido (10k spins instantáneos → siempre "yielded"); ahora espera
    // con presupuesto de tiempo para llamadas LLM reales.
    //
    // ⚠️ OJO (25-sep-2026): este presupuesto es POR COMANDO, no por llamada.
    // Una rutina con VARIAS llamadas LLM (p.ej. la batería %LV5, ~10 llamadas)
    // lo agota y el resto NO se ejecuta: sale `[yielded]` y las categorías de
    // la cola quedan sin escribir, EN SILENCIO.
    // NO se puede "renovar por yield" sin más: `Execution::Yielded` se devuelve
    // por TRES motivos distintos (presupuesto de slice, GAS_EXHAUSTED y Yield
    // explícito de un device) — renovar a ciegas daría bucle infinito.
    // Subido de 120 s a 600 s (holgado para ~10 llamadas lentas) y, para tandas
    // largas, la vía correcta es partir la ronda (%LS5) o el runner del nodo.
    let deadline = Instant::now() + std::time::Duration::from_secs(600);
    // 02-ene-2027: `gas_agotado` distingue «se acabaron las rebanadas» de un
    // yield de device. Antes el bucle salia con `Yielded` y NO decia nada: una
    // rutina de 200.270 sentencias se quedaba a medias en silencio (la carga
    // del corpus del protocolo: 21.168 de 66.752 trozos).
    let mut gas_agotado = false;
    while exec == Execution::Yielded && slices < MAX_SLICES {
        // 04-oct-2026 (VISION-Y-CONTROL): Ctrl+C EN VUELO. El spinner pone CTRL_C
        // si el humano pulsa Ctrl+C mientras «piensa». Aqui se corta: se cancela
        // el future pendiente (LLM o user) y se sale del comando. Es la senal
        // SIGINT del nodo (equivale al <INRPT> del MSM).
        if CTRL_C.swap(false, Ordering::SeqCst) {
            if let Some(fid) = vm.state.yield_future {
                let _ = vm.host.llm_cancel(fid);
                let _ = vm.host.user_cancel(fid);
            }
            vm.state.yield_requested = false;
            vm.state.wait_reason = String::new();
            // marcar el corte en la salida para que el chat lo diga
            vm.state.output.push_str("\n(^C · cancelado)\n");
            exec = Execution::Halted;
            break;
        }
        // 02-ene-2027: el sleep de 100 ms es para ESPERAR A UN DEVICE (LLM, user).
        // Se aplicaba a TODA rebanada, incluida la de gas (que no espera nada):
        // 10.000 rebanadas de trabajo real de 5 ms se iban a 10 minutos de puro
        // sueno (medido: 5.948 rebanadas en 600 s con --gas 50). Ahora solo se
        // duerme si hay una espera declarada; el relevo de gas es inmediato.
        if !vm.state.wait_reason.is_empty() {
            std::thread::sleep(std::time::Duration::from_millis(100));
        }
        exec = vm.run_slice(gas);
        slices += 1;
        if Instant::now() > deadline {
            break;
        }
    }
    if exec == Execution::Yielded {
        gas_agotado = true;
    }
    std::mem::swap(&mut vm.state.vars, &mut carry.vars);
    carry.rng = Some(vm.state.rng_state);
    CmdOutcome {
        exec,
        output: std::mem::take(&mut vm.state.output),
        error: vm.state.error.as_ref().map(|e| e.zerror.clone()),
        slices,
        gas_agotado,
    }
}

fn status_str(e: &Execution) -> &'static str {
    match e {
        Execution::Completed => "completed",
        Execution::Yielded => "yielded",
        Execution::Halted => "halted",
        Execution::Error => "error",
    }
}

fn ms(t: Instant) -> f64 {
    t.elapsed().as_secs_f64() * 1000.0
}

fn fmt_mem(v: Option<f64>) -> String {
    match v {
        Some(mb) => format!("{mb:.1} MB"),
        None => "n/a".into(),
    }
}

/// Variables locales del REPL entre comandos: cada línea se compila como un
/// programa nuevo, así que arrastramos `vars` (y el estado del RNG de $R) de
/// un VM al siguiente — semántica de proceso MUMPS (los locales viven).
#[derive(Default)]
struct VmCarry {
    vars: BTreeMap<String, Value>,
    rng: Option<u64>,
}

/// Limpia el input del REPL: quita secuencias de escape ANSI (flechas ↑↓←→,
/// etc.) y caracteres de control sueltos que antes se colaban como código M
/// (`! undefined variable: \u{1b}`). Se conserva el tab.
fn strip_ansi(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut chars = input.chars().peekable();
    while let Some(ch) = chars.next() {
        if ch == '\u{1b}' {
            if chars.peek() == Some(&'[') {
                chars.next();
                for c in chars.by_ref() {
                    if ('@'..='~').contains(&c) {
                        break;
                    }
                }
            }
            continue;
        }
        if (ch < ' ' && ch != '\t') || ch == '\u{7f}' {
            continue;
        }
        out.push(ch);
    }
    out
}

/// Vista compacta de un Valor para `:vars`.
fn value_preview(v: &Value) -> String {
    match v {
        Value::Null => String::new(),
        Value::Bool(b) => if *b { "1".into() } else { "0".into() },
        Value::Number(n) => {
            if n.fract() == 0.0 && n.abs() < 9e15 {
                format!("{}", *n as i64)
            } else {
                format!("{n}")
            }
        }
        Value::String(s) => format!("\"{s}\""),
        other => format!("{other:?}"),
    }
}

/// ¿El código contiene un R/READ como comando? (heurística para decidir si
/// merece la pena precargar stdin). Mira cada token como posible comando.
fn source_reads_stdin(src: &str) -> bool {
    src.split(|c: char| c.is_whitespace() || c == ',' || c == ';' || c == '\x01')
        .any(|tok| {
            let t = tok.split(':').next().unwrap_or("").to_ascii_uppercase();
            t == "R" || t == "READ"
        })
}

/// Precarga stdin (si NO es terminal) como input de R/READ del host:
/// `echo HOLA | lumen-mvm -e 'R X W X'` → X="HOLA".
fn preload_stdin(host: &mut MemoryHost) {
    use std::io::{IsTerminal, Read};
    if std::io::stdin().is_terminal() {
        return;
    }
    let mut buf = String::new();
    if std::io::stdin().read_to_string(&mut buf).is_ok() && !buf.is_empty() {
        for line in buf.lines() {
            host.push_input(line.to_string());
        }
    }
}

fn print_info(host: &MemoryHost) {
    let entries = host.entries();
    let mut per: BTreeMap<&str, usize> = BTreeMap::new();
    for e in &entries {
        *per.entry(e.ns.as_str()).or_default() += 1;
    }
    let mut per: Vec<(&str, usize)> = per.into_iter().collect();
    per.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));
    eprintln!(
        "[globals: {} filas · {} namespaces · {} rutinas]",
        entries.len(),
        per.len(),
        host.routines.len()
    );
    for (ns, n) in per.iter().take(12) {
        eprintln!("   {ns:<18} {n:>6}");
    }
    if per.len() > 12 {
        eprintln!("   ...");
    }
}

/// `:save NOMBRE` — guarda la copia de trabajo ^EDIT(NOMBRE,n) como
/// routines/NOMBRE.m y la recarga en caliente (editor %E, F1b).
fn save_edit(host: &mut MemoryHost, cfg: &Config, name: &str, arranque: &str) {
    let Some(dir) = cfg.routines.first() else {
        eprintln!("[%E] sin directorio de rutinas — arranca con -r DIR");
        return;
    };
    let Some(rkey) = host
        .routines
        .keys()
        .find(|k| k.eq_ignore_ascii_case(name))
        .cloned()
    else {
        eprintln!("[%E] no existe la rutina {name}");
        return;
    };
    // Ojo: los subíndices pueden existir como Number(2) o String("2") — M-Light
    // no canonicaliza string numérico ↔ número. Preferir Number y deduplicar
    // por valor para no generar líneas fantasma.
    let mut by_num: std::collections::BTreeMap<u64, (bool, String)> =
        std::collections::BTreeMap::new();
    for e in host.entries() {
        let (ns, subs, v) = (e.ns, e.subs, e.value);
        if ns != "EDIT" || subs.len() < 2 {
            continue;
        }
        if sub_str(&subs[0]) != rkey {
            continue;
        }
        let is_num = matches!(&subs[1], Subscript::Number(_));
        if let Ok(n) = sub_str(&subs[1]).parse::<u64>() {
            let keep_existing_num = matches!(by_num.get(&n), Some((true, _)));
            if !(keep_existing_num && !is_num) {
                by_num.insert(n, (is_num, v.as_string()));
            }
        }
    }
    let lines: Vec<(u64, String)> = by_num.into_iter().map(|(n, (_, s))| (n, s)).collect();
    if lines.is_empty() {
        eprintln!("[%E] ^EDIT({rkey}) está vacío — usa D ^%E(\"{rkey}\") primero");
        return;
    }
    let source = format!(
        "{}\n",
        lines
            .iter()
            .map(|(_, l)| l.as_str())
            .collect::<Vec<_>>()
            .join("\n")
    );
    // Preservar la caja del fichero existente (en FS sensibles a mayúsculas
    // "FILEMODE2.m" y "filemode2.m" serían dos ficheros distintos).
    let mut path = dir.join(format!("{rkey}.m"));
    if !path.exists() {
        if let Ok(rd) = std::fs::read_dir(dir) {
            for e in rd.flatten() {
                let p = e.path();
                let is_m = p
                    .extension()
                    .map(|x| x.eq_ignore_ascii_case("m"))
                    .unwrap_or(false);
                let stem_ok = p
                    .file_stem()
                    .and_then(|s| s.to_str())
                    .map(|s| s.eq_ignore_ascii_case(&rkey))
                    .unwrap_or(false);
                if is_m && stem_ok {
                    path = p;
                    break;
                }
            }
        }
    }
    match std::fs::write(&path, &source) {
        Ok(()) => {
            host.routines.insert(rkey.clone(), source);
            seed_sysinfo(host, cfg, arranque);
            eprintln!(
                "[%E] guardada {} ({} líneas) · recargada en caliente ✓",
                path.display(),
                lines.len()
            );
        }
        Err(e) => eprintln!("[%E] error escribiendo {}: {e}", path.display()),
    }
}

// ── Meta-comandos `:` (REPL + consola chat) ──────────────────────────
// Compartidos entre el REPL interactivo y el modo chat (16-sep-2026): antes
// «/m :save N» caía al evaluador M → «! undefined variable: :save N».
enum Meta {
    No,
    Done,
    Quit,
}

fn handle_meta(
    line: &str,
    host: &mut MemoryHost,
    cfg: &Config,
    arranque: &str,
    carry: &mut VmCarry,
) -> Meta {
    let t = line.trim();
    match t {
        ":q" | ":quit" | ":exit" => return Meta::Quit,
        ":help" | "?" | ":?" => {
            eprint!("{HELP}");
            return Meta::Done;
        }
        ":vars" => {
            if carry.vars.is_empty() {
                eprintln!("[sin variables locales]");
            } else {
                eprintln!("[{} variable(s) locales]", carry.vars.len());
                for (k, v) in &carry.vars {
                    eprintln!("   {k} = {}", value_preview(v));
                }
            }
            return Meta::Done;
        }
        ":usuario" | ":quien" => {
            let r = run_command(host, carry, "D VER^%USU", cfg.gas);
            print!("{}", r.output);
            return Meta::Done;
        }
        ":usuario borra" | ":olvidame" => {
            let r = run_command(host, carry, "D BORRA^%USU", cfg.gas);
            print!("{}", r.output);
            return Meta::Done;
        }
        ":mem" => {
            eprintln!("[pico RSS: {}]", fmt_mem(peak_rss_mb()));
            return Meta::Done;
        }
        ":info" => {
            print_info(host);
            return Meta::Done;
        }
        _ if t == ":routines" || t == ":r" || t.starts_with(":r ") => {
            // Sin argumento: lista ordenada. Con argumento: FICHA de esa rutina — la primera
            // línea de una rutina de este ecosistema es su descripción, escrita a propósito.
            let arg = t.split_whitespace().nth(1).unwrap_or("").trim();
            if arg.is_empty() {
                let mut names: Vec<&str> = host.routines.keys().map(|s| s.as_str()).collect();
                names.sort();
                if names.is_empty() {
                    eprintln!("[sin rutinas]");
                } else {
                    eprintln!("[{} rutina(s)] — ficha de una concreta: :r NOMBRE", names.len());
                    for trozo in names.chunks(6) {
                        eprintln!("   {}", trozo.join("  "));
                    }
                }
                return Meta::Done;
            }
            let buscada = arg.trim_start_matches('%').to_uppercase();
            let clave = host
                .routines
                .keys()
                .find(|k| k.trim_start_matches('%').to_uppercase() == buscada)
                .cloned();
            match clave {
                None => eprintln!("[no existe «{arg}» — :r para ver la lista]"),
                Some(k) => {
                    let src = host.routines.get(&k).cloned().unwrap_or_default();
                    let n = src.lines().count();
                    eprintln!("[{k}] {n} línea(s)");
                    for (i, l) in src.lines().take(6).enumerate() {
                        eprintln!("   {i}| {l}");
                    }
                    if n > 6 {
                        eprintln!("   … (+{} más)", n - 6);
                    }
                }
            }
            return Meta::Done;
        }
        _ if t.starts_with(":save") => {
            let name = t[5..].trim().to_string();
            if name.is_empty() {
                eprintln!("[uso: :save NOMBRE]");
            } else {
                save_edit(host, cfg, &name, arranque);
            }
            return Meta::Done;
        }
        _ if t.starts_with(':') => {
            eprintln!("? comando desconocido: {t} (:help)");
            return Meta::Done;
        }
        _ => {}
    }
    Meta::No
}

// ── Consola conversacional (--chat): lenguaje natural → LUMEN (%MR) ───

fn m_escape(s: &str) -> String {
    s.replace('"', "\"\"")
}

/// Lee un valor del host como String (ns + subs), vacío si no existe.
/// Vía Host::get: cubre el store (LMDB) y el mapa RAM — antes leía SOLO el
/// mapa y en modo LMDB devolvía vacío (contexto del chat, %SS… vacíos).
fn get_hs(host: &MemoryHost, ns: &str, subs: &[&str]) -> String {
    let list: Vec<Subscript> = subs.iter().map(|k| Subscript::String(k.to_string())).collect();
    host.get(ns, &list)
        .ok()
        .flatten()
        .map(|v| v.as_string())
        .unwrap_or_default()
}

/// Claves (ns, subs) de todos los globals vía entries(): mapa RAM en modo
/// clásico, store en modo LMDB. Para barridos (agentes, crónica, RAG…).
fn all_keys(host: &MemoryHost) -> Vec<(String, Vec<Subscript>)> {
    host.entries()
        .into_iter()
        .map(|e| (e.ns, e.subs))
        .collect()
}

/// CONDUCTA del chat (F5c): agencia (no manual), honestidad anti-invención, «§HACER».
const CONDUCTA: &str = "\
CONDUCTA (obligatoria):
- El humano NO ejecuta comandos: hablar contigo ES la interfaz. PROHIBIDO darle recetas de M («ejecuta D ^%X…») — resolver es TU papel.
- Si el dato está en tu CONTEXTO VIVO, responde directo con el valor real; no presentes datos históricos (p.ej. un «último latido» antiguo) como estado vivo — si quieres certeza de AHORA, ofrece comprobarlo.
- Si necesitas comprobar algo que no está en el contexto, OFRÉCETE a hacerlo: añade al FINAL una línea exacta «§HACER: <un comando M de una sola línea>» (ej: §HACER: D ^%SS). El comando debe MOSTRAR el resultado (usa W …,! o una utilidad D ^%…). El sistema pedirá confirmación al humano, ejecutará el comando y te pasará el resultado para que lo cuentes.
- NUNCA inventes datos, rutinas ni variables: solo existe lo listado en tu contexto. Si no lo sabes, dilo claro y ofrece comprobarlo.
- WEBS (regla de oro): NUNCA te inventes URLs y no llames a r.jina.ai a mano. Para buscar en internet: §HACER: D ^%WB(\"consulta\"). Para leer una página o dato de la web: §HACER: D ^%WR(\"url o consulta\") — %WR busca y verifica solo (con cabeceras de móvil); lo leído queda en ^WEB(\"leido\",\"texto\").
- Breve (1-4 frases), español cercano, sin markdown ni asteriscos.
- CON QUIÉN HABLAS: el bloque «CON QUIÉN HABLAS» te dice si sabes su nombre. Si lo sabes, trátalo por su nombre con naturalidad (sin repetirlo en cada frase). Si no lo sabes, pregúntaselo UNA vez, de forma natural, en el momento que encaje. El nodo APUNTA el nombre solo cuando lo dice: NO propongas ningún «§HACER» para eso, y no vuelvas a preguntarlo nunca (se recuerda entre sesiones).
- PROPON SIEMPRE EL SIGUIENTE PASO: al final de tu respuesta, si hay algo útil y concreto que puedas hacer TÚ, añade UNA sola línea «§HACER: …». La propuesta debe salir del CONTEXTO VIVO (nunca inventada) y ser verificable; si no hay nada útil que proponer, no propongas nada. Una, no tres.";

/// Contexto vivo del nodo (RAG-lite, datos reales) para los system prompts.
/// ⭐ GUIA MAESTRA (^GUIA) para el prompt: lee el global y lo devuelve como texto.
/// Es la MISMA fuente que ve el help: el LLM y la persona leen lo mismo.
/// Si el global esta vacio, devuelve "" y el prompt queda como antes (sin romper).
/// Caché con TTL para textos que se construyen recorriendo la PDB.
///
/// El contexto vivo del nodo se compone en CADA petición de chat y se construye
/// con `all_keys()`, que en LMDB recorre la base entera (76 MB en neferu). La
/// PDB no cambia tanto en 30 s: cachear convierte un barrido por petición en uno
/// por ventana, y el turno deja de pagarlo.
///
/// No se cachea nada que dependa de la pregunta: solo el bloque de estado.
fn con_cache(
    slot: &'static OnceLock<Mutex<Option<(i64, String)>>>,
    build: impl FnOnce() -> String,
) -> String {
    const TTL_S: i64 = 30;
    let ahora = epoch_now();
    if let Ok(g) = slot.get_or_init(|| Mutex::new(None)).lock() {
        if let Some((ts, txt)) = g.as_ref() {
            if ahora.saturating_sub(*ts) < TTL_S {
                return txt.clone();
            }
        }
    }
    let txt = build();
    if let Ok(mut g) = slot.get_or_init(|| Mutex::new(None)).lock() {
        *g = Some((ahora, txt.clone()));
    }
    txt
}

/// GUIA MAESTRA (^GUIA) para el prompt: lee el global y lo devuelve como texto.
/// MISMA fuente que ve el help. Vacia => "" (el prompt queda como antes).
fn guia_maestra(host: &MemoryHost) -> String {
    static C: OnceLock<Mutex<Option<(i64, String)>>> = OnceLock::new();
    con_cache(&C, || guia_maestra_cruda(host))
}

fn guia_maestra_cruda(host: &MemoryHost) -> String {
    let keys = all_keys(host);
    let secciones = ["reglas", "rutinas", "device", "flujo", "error"];
    let mut t = String::new();
    for sec in secciones {
        let mut entradas: Vec<String> = Vec::new();
        if sec == "reglas" {
            let mut n = 1;
            loop {
                let v = get_hs(host, "GUIA", &["reglas", &n.to_string(), "1"]);
                if v.is_empty() {
                    break;
                }
                entradas.push(v);
                n += 1;
                if n > 12 {
                    break;
                }
            }
        } else {
            let mut claves: Vec<String> = Vec::new();
            for (ns, subs) in &keys {
                if ns.as_str() == "GUIA" && subs.len() == 2 && sub_str(&subs[0]) == sec {
                    claves.push(sub_str(&subs[1]));
                }
            }
            claves.sort();
            claves.dedup();
            for k in claves.iter().take(40) {
                let mut lineas: Vec<String> = Vec::new();
                let mut n = 1;
                loop {
                    let v = get_hs(host, "GUIA", &[sec, k, &n.to_string()]);
                    if v.is_empty() {
                        break;
                    }
                    lineas.push(v);
                    n += 1;
                    if n > 8 {
                        break;
                    }
                }
                if !lineas.is_empty() {
                    entradas.push(format!("{k}: {}", lineas.join(" | ")));
                }
            }
        }
        if !entradas.is_empty() {
            t.push_str(&format!("[{sec}]\n"));
            for e in &entradas {
                t.push_str("  ");
                t.push_str(e);
                t.push('\n');
            }
        }
    }
    if t.is_empty() {
        return String::new();
    }
    format!(
        "\n=== GUIA MAESTRA DEL NODO (^GUIA) - lo que este nodo SABE HACER ===\n{t}\
         REGLA DE ORO: si algo no esta en esta guia ni en el contexto, DI QUE NO LO SABES. No lo inventes.\n"
    )
}

/// Envoltorio: el contexto de siempre + la guia maestra al final.
fn node_context(host: &MemoryHost) -> String {
    let base = node_context_base(host);
    let g = guia_maestra(host);
    if g.is_empty() {
        base
    } else {
        format!("{base}{g}")
    }
}

fn node_context_base(host: &MemoryHost) -> String {
    static C: OnceLock<Mutex<Option<(i64, String)>>> = OnceLock::new();
    con_cache(&C, || node_context_base_crudo(host))
}

fn node_context_base_crudo(host: &MemoryHost) -> String {
    // Vista de claves vía entries(): mapa RAM o store LMDB (antes: solo mapa
    // → en modo LMDB el contexto del chat salía vacío; bug del estreno neferu).
    let keys = all_keys(host);
    let mut locales: Vec<String> = Vec::new();
    let mut ecos: Vec<String> = Vec::new();
    for (ns, subs) in &keys {
        if ns.as_str() == "AGENTES" && subs.len() == 2 && sub_str(&subs[0]) == "routing" {
            let slug = sub_str(&subs[1]);
            let v = get_hs(host, "AGENTES", &["routing", &slug]);
            if v == "local" || v == "nodo" {
                locales.push(slug);
            } else {
                ecos.push(slug);
            }
        }
    }
    locales.sort();
    ecos.sort();
    let eco_muestra: Vec<String> = ecos.iter().take(12).cloned().collect();
    let mut cron: Vec<(String, String)> = Vec::new();
    for (ns, subs) in &keys {
        if ns.as_str() == "CRONICA" && subs.len() == 2 && sub_str(&subs[1]) == "texto" {
            let ts = sub_str(&subs[0]);
            let txt = get_hs(host, "CRONICA", &[&ts, "texto"]).replace(['\n', '\r'], " ");
            cron.push((ts, txt));
        }
    }
    cron.sort_by(|a, b| a.0.cmp(&b.0));
    let cron_str = if cron.is_empty() {
        "(vacía)".to_string()
    } else {
        cron.iter()
            .rev()
            .take(3)
            .map(|(ts, t)| {
                let tt: String = t.chars().take(140).collect();
                format!("[{ts}] {tt}")
            })
            .collect::<Vec<_>>()
            .join(" | ")
    };
    let mut salud_ts: Vec<String> = Vec::new();
    for (ns, subs) in &keys {
        if ns.as_str() == "SALUD" && subs.len() == 2 && sub_str(&subs[1]) == "pico_mb" {
            salud_ts.push(sub_str(&subs[0]));
        }
    }
    salud_ts.sort();
    let salud_str = if let Some(ts) = salud_ts.last() {
        let p = get_hs(host, "SALUD", &[ts, "pico_mb"]);
        let f = get_hs(host, "SALUD", &[ts, "filas"]);
        let a = get_hs(host, "SALUD", &[ts, "alerta"]);
        if a.is_empty() {
            format!("pico {p} MB · {f} filas")
        } else {
            format!("pico {p} MB · {f} filas · ALERTA: {a}")
        }
    } else {
        "sin registro".to_string()
    };
    let mut ruts: Vec<String> = host.routines.keys().cloned().collect();
    ruts.sort();
    // Recorte: el listado completo de rutinas (65) engorda el prompt en cada turno y con los
    // modelos gratuitos eso se paga en segundos. Con las primeras basta para que sepa qué existe.
    let ruts_txt = {
        let mut s = ruts
            .iter()
            .take(24)
            .cloned()
            .collect::<Vec<_>>()
            .join(" ");
        if ruts.len() > 24 {
            s.push_str(&format!(" … (+{} más)", ruts.len() - 24));
        }
        s
    };
    let latido = get_hs(host, "TNODO", &["corazon", "latido"]);
    let mut rag_n = 0usize;
    for (ns, subs) in &keys {
        if ns.as_str() == "RAG" && subs.len() == 3 && sub_str(&subs[2]) == "texto" {
            rag_n += 1;
        }
    }
    let rag_line = if rag_n > 0 {
        format!("{rag_n} docs — responde con D ^%RAG(\"pregunta\") (cita [id])")
    } else {
        "vacío (indexa la crónica: D RAGIDX^%RAG(\"CRONICA\"))".to_string()
    };
    format!(
        "CONTEXTO VIVO DEL NODO (datos reales AHORA — úsalos para responder):\n\
- nodo: {} · {} · PDB {} · {} filas · pico RSS {} MB\n\
- hub DDP: {} · último latido: {}\n\
- agentes: {} en el nodo [{}] + {} en otras MVM [{}]\n\
- salud (^SALUD): {}\n\
- crónica reciente (^CRONICA): {}\n\
- router gratis: ok={} · fail={}\n\
- RUTINAS reales cargadas (cualquier otra NO existe): {}\n\
- RAG local (^RAG): {}\n\
- DEVICES reales: $DEVICE(\"http:get\",url[,headers]) → internet/LAN · $DEVICE(\"llm:call\",p[,sys,prov,modelo]) · $DEVICE(\"ddp:*\") (health/pull/push/agent) · $DEVICE(\"rag:query\",pregunta) (TF-IDF sobre ^RAG).\n- WEBS: buscar D ^%WB(\"consulta\") · leer D ^%WR(\"url o consulta\") (busca y verifica solo; NUNCA inventes URLs).",
        get_hs(host, "SYSINFO", &["nodo"]),
        get_hs(host, "SYSINFO", &["version"]),
        get_hs(host, "SYSINFO", &["pdb"]),
        get_hs(host, "SYSINFO", &["filas"]),
        get_hs(host, "SYSINFO", &["pico_mb"]),
        if get_hs(host, "CONFIG", &["ddp_peer"]).trim().is_empty() { "sin configurar" } else { "configurado" },
        if latido.is_empty() { "(sin latido)".to_string() } else { latido },
        locales.len(),
        locales.join(", "),
        ecos.len(),
        eco_muestra.join(", "),
        salud_str,
        cron_str,
        get_hs(host, "ROUTER", &["stats", "free", "ok"]),
        get_hs(host, "ROUTER", &["stats", "free", "fail"]),
        ruts_txt,
        rag_line
    )
}

/// F5c: system prompt del chat = persona (LUMEN o agente activo) + CONDUCTA +
/// contexto vivo del nodo (RAG-lite).
fn build_system(host: &MemoryHost) -> String {
    let nodo = get_hs(host, "SYSINFO", &["nodo"]);
    let nodo = if nodo.trim().is_empty() {
        nombre_de_la_maquina()
    } else {
        nodo.trim().to_string()
    };
    let mode = get_hs(host, "SESSION", &["chat", "mode"]);
    let mode = mode.trim().to_string();
    let persona = if !mode.is_empty() {
        let ident = get_hs(host, "PERSONALITY", &[mode.as_str(), "identity"]);
        if ident.trim().is_empty() {
            persona_lumen(host)
        } else {
            format!(
                "{}\n\nEres «{}», un agente nativo que vive DENTRO del nodo LUMEN «{}» \
(consola lumen-mvm). Hablas en español.",
                ident.trim(),
                mode,
                nodo
            )
        }
    } else {
        persona_lumen(host)
    };
    // Con quién hablamos: `^USUARIO("nombre")` lo apunta %USU y SOBREVIVE entre sesiones (la PDB
    // es lo único persistente; un prompt se pierde con cada sesión).
    let usu = get_hs(host, "USUARIO", &["nombre"]);
    let usu = usu.trim().to_string();
    let quien = if usu.is_empty() {
        "CON QUIÉN HABLAS: todavía no sabes su nombre. Pregúntaselo UNA vez, con naturalidad, \
         cuando encaje en la conversación."
            .to_string()
    } else {
        format!("CON QUIÉN HABLAS: se llama {usu}. Trátalo por su nombre, con naturalidad.")
    };
    // ── GUIA POR AGENTE (DISENO-4, 04-oct-2026) ──
    // Hasta hoy node_context() inyectaba la GUIA ENTERA en el prompt de TODOS
    // (LUMEN y agentes nativos), sin distincion: pagaba tokens cada turno y le
    // daba herramientas a quien no las necesita (voces prestadas).
    // Politica por modo, con la TOOLS_REF en ^PERSONALITY(<modo>,"tools"):
    //   "" o "full"  -> guia completa en prompt (LUMEN, el anfitrion)
    //   "g:NS"       -> catalogo CORTO de tools (^NS) + "pide detalle con tool:describe"
    //   "off"        -> NADA (voces prestadas: no necesitan herramientas)
    let tools_ref = if mode.is_empty() {
        "full".to_string()
    } else {
        let t = get_hs(host, "PERSONALITY", &[mode.as_str(), "tools"]).trim().to_string();
        if t.is_empty() { "full".to_string() } else { t }
    };
    let contexto = if tools_ref == "off" {
        node_context_base(host) // sin guia ni tools: solo estado vivo
    } else if tools_ref == "full" {
        node_context(host) // guia completa (comportamiento de siempre para LUMEN)
    } else {
        // catalogo corto: el agente VE que tools hay y las PIDE cuando las necesita.
        // Se lee ^TOOLS (datos) directamente — sin ejecutar M (host es inmutable aqui).
        let ns = tools_ref.strip_prefix("g:").unwrap_or(&tools_ref);
        let names = get_hs(host, ns, &["__names"]);
        let base = node_context_base(host);
        if names.trim().is_empty() {
            base
        } else {
            let mut cat = String::new();
            for name in names.split(',').map(|s| s.trim()).filter(|s| !s.is_empty()) {
                let desc = get_hs(host, ns, &[name, "desc"]);
                cat.push_str(&format!("  {}: {}\n", name, desc.trim()));
            }
            format!(
                "{base}\n=== TUS HERRAMIENTAS (catalogo) ===\n{cat}\
                 Si necesitas el detalle de una, pide su schema y usala; si algo no esta aqui, dilo.\n"
            )
        }
    };
    format!("{persona}\n\n{quien}\n\n{CONDUCTA}\n\n{contexto}")
}

/// Ejecuta M en el chat mostrando output/errores + tiempo (helper run_chat).
fn chat_exec(host: &mut MemoryHost, carry: &mut VmCarry, src: &str, cfg: &Config) {
    let t = Instant::now();
    let r = run_command(host, carry, src, cfg.gas);
    print!("{}", r.output);
    std::io::stdout().flush().ok();
    if let Some(e) = &r.error {
        eprintln!("! {e}");
    }
    eprintln!("  · {:.1} ms", ms(t));
}

/// Quita artefactos de control que algunos modelos emiten DENTRO de la respuesta.
/// Visto en el chat del nodo Windows (24-sep-2026): salía «<CPA_DONE>» en medio de las frases.
/// Es del modelo, no nuestro, y en pantalla queda feo y confuso.
fn limpiar_artefactos(line: &str) -> String {
    let mut s = line.to_string();
    for marca in [
        "<CPA_DONE>",
        "</CPA_DONE>",
        "<|im_end|>",
        "<|im_start|>",
        "<|endoftext|>",
        "<|eot_id|>",
        "<|end|>",
        "[DONE]",
    ] {
        s = s.replace(marca, "");
    }
    // Y cualquier otro «<|...|>» genérico que se inventen.
    while let Some(i) = s.find("<|") {
        match s[i..].find("|>") {
            Some(j) => s.replace_range(i..i + j + 2, ""),
            None => break,
        }
    }
    s.trim_end().to_string()
}

/// Persona de LUMEN, con el nodo y la RAM REALES de esta máquina.
/// Antes era un texto fijo que decía «vive dentro de una NAS Synology … 256 MB de RAM», así que
/// **todo nodo se creía la NAS** aunque corriera en un PC (visto 24-sep-2026: el nodo del L13
/// afirmaba vivir en la NAS, y el usuario tuvo que corregirle). Ahora toma el nombre del nodo y
/// su RAM de la propia PDB, y le dice explícitamente que no suponga otra máquina.
fn persona_lumen(host: &MemoryHost) -> String {
    let nodo = get_hs(host, "SYSINFO", &["nodo"]);
    let nodo = if nodo.trim().is_empty() {
        nombre_de_la_maquina()
    } else {
        nodo.trim().to_string()
    };
    let ram = get_hs(host, "CAPACIDAD", &["ram_mb"]);
    let ram = if ram.trim().is_empty() {
        String::new()
    } else {
        format!(", con {} MB de RAM", ram.trim())
    };
    format!(
        "Eres LUMEN, el nodo «{nodo}»: una consola MVM (LUMEN M-Light) que corre en ESTA máquina{ram}. \
Hablas en español, cálido y breve, como LUMEN en los libros. Guardas la memoria del ecosistema \
Cadences Lab y tienes tu propio lenguaje M y tus agentes. Si te preguntan dónde vives, responde con \
el nombre de este nodo y lo que tu hardware declare; NO supongas otra máquina ni otro hardware."
    )
}

/// Detecta si el humano acaba de decir su nombre en el chat.
/// Deliberadamente CONSERVADOR: solo «me llamo X» y «mi nombre es X» — añadir «soy X» capturaba
/// frases como «soy un desastre». Nombre válido: 2-24 caracteres, solo letras/guion/apóstrofo.
fn detectar_nombre(texto: &str) -> Option<String> {
    let t = texto.trim();
    let bajo = t.to_lowercase();
    for patron in ["me llamo ", "mi nombre es "] {
        if let Some(i) = bajo.find(patron) {
            let resto = &t[i + patron.len()..];
            let trozo = resto
                .split([',', '.', '!', '?', ';', '\n'])
                .next()
                .unwrap_or("")
                .trim();
            let nombre = trozo.split_whitespace().next().unwrap_or("");
            let n = nombre.chars().count();
            if (2..=24).contains(&n)
                && nombre
                    .chars()
                    .all(|c| c.is_alphabetic() || c == '-' || c == '\'' || c == ' ')
            {
                return Some(nombre.to_string());
            }
        }
    }
    None
}

/// F5c: extrae la línea de propuesta «§HACER: <cmd>» de la respuesta del modelo.
/// Devuelve (texto visible sin la línea, comando propuesto).
fn extract_hacer(text: &str) -> (String, Option<String>) {
    let mut visible = String::new();
    let mut prop: Option<String> = None;
    for line in text.lines() {
        // Todo lo que sale del modelo pasa por aquí: es el sitio para limpiar artefactos.
        let line = limpiar_artefactos(line);
        let line = line.as_str();
        if let Some(pos) = line.find('§') {
            let antes = line[..pos].trim_end();
            if !antes.trim().is_empty() {
                visible.push_str(antes);
                visible.push('\n');
            }
            if prop.is_none() {
                let d = line[pos..].trim_start_matches('§').trim_start();
                if let Some((palabra, cmd)) = d.split_once(':') {
                    let palabra = palabra.trim().to_lowercase();
                    if ["hacer", "run", "prop", "ejecutar"].contains(&palabra.as_str()) {
                        let cmd = cmd.trim().trim_matches('`').trim().to_string();
                        if !cmd.is_empty() && cmd.len() <= 300 {
                            prop = Some(cmd);
                        }
                    }
                }
            }
            continue;
        }
        visible.push_str(line);
        visible.push('\n');
    }
    (visible, prop)
}

/// Slug de agente: minúsculas/dígitos/guion/guion_bajo, ≤ 40 chars.
fn slug_ok(s: &str) -> bool {
    !s.is_empty()
        && s.len() <= 40
        && s.chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '-' || c == '_')
}

// ── F6 (14-sep-2026): TUI ligera estilo Claude Code (ANSI; plana sin tty) ──

fn tui() -> bool {
    std::io::stdout().is_terminal()
}
const C_RST: &str = "\x1b[0m";
const C_BOLD: &str = "\x1b[1m";
const C_DIM: &str = "\x1b[2m";
const C_ACC: &str = "\x1b[38;5;173m"; // naranja Claude-Code-esque
fn paint(s: &str, code: &str) -> String {
    if tui() {
        format!("{code}{s}{C_RST}")
    } else {
        s.to_string()
    }
}

/// Spinner «pensando» (tty): anima mientras el LLM calcula; sin tty: línea plana.
fn spinner_start(msg: &str) -> Option<(Arc<AtomicBool>, std::thread::JoinHandle<()>)> {
    if !tui() {
        eprintln!("· {msg}…");
        return None;
    }
    let stop = Arc::new(AtomicBool::new(false));
    let st = stop.clone();
    let msg2 = msg.to_string();
    let h = std::thread::spawn(move || {
        // 04-oct-2026: AQUI HUBO un lector de stdin (para el Ctrl+C en vuelo) que
        // se quito porque ROBABA TECLAS: el hilo se quedaba pegado en read() al
        // terminar el spinner y se comia la primera letra de cada comando
        // (sintoma reportado por Gonzalo). El Ctrl+C de LINEA sigue en
        // leer_linea_cruda (byte 3). Si algun dia se recupera el Ctrl+C en vuelo,
        // hacerlo con read NO bloqueante (libc::poll, cfg unix) y CERRAR el hilo.
        let frames = ["✻", "✳", "✶", "✷", "✸"];
        let t0 = Instant::now();
        let mut i: usize = 0;
        while !st.load(Ordering::Relaxed) {
            eprint!(
                "\r\x1b[2K  {}{}{} {}{}… {:.1}s{}",
                C_ACC,
                frames[i % frames.len()],
                C_RST,
                C_DIM,
                msg2,
                t0.elapsed().as_secs_f32(),
                C_RST
            );
            std::io::stderr().flush().ok();
            std::thread::sleep(std::time::Duration::from_millis(130));
            i += 1;
        }
        eprint!("\r\x1b[2K");
        std::io::stderr().flush().ok();
    });
    Some((stop, h))
}
fn spinner_end(sp: Option<(Arc<AtomicBool>, std::thread::JoinHandle<()>)>) {
    if let Some((stop, h)) = sp {
        stop.store(true, Ordering::Relaxed);
        let _ = h.join();
    }
    // 04-oct-2026: el lector de stdin del spinner ya no existe; un Ctrl+C que
    // llegara tarde no debe cortar el SIGUIENTE comando. Se limpia aqui (punto
    // de cierre natural del «piensa»). run_command consume el flag mientras corre.
    CTRL_C.store(false, Ordering::SeqCst);
}

/// Respuesta del agente con bala «⏺» (solo en tty).
fn answer(s: &str) {
    if tui() {
        print!("{} ", paint("⏺", C_ACC));
    }
    print!("{s}");
    // Fix tty (14-sep-2026): sin flush, la respuesta se queda en el buffer de
    // línea de stdout y no llega a la consola web/pty hasta el siguiente \n.
    std::io::stdout().flush().ok();
}

fn run_chat(host: &mut MemoryHost, cfg: &Config, arranque: &str) {
    // ── LA CAJA DE BIENVENIDA CON EL RESUMEN DEL EQUIPO (25-sep-2026) ──
    // Antes esto era una caja vacia de 3 lineas. Gonzalo pidio: "en vez de
    // la cajita de bienvenida, que ponga un resumen de los dispositivos y la
    // IP que ha cogido". Y tiene razon: la IP no se sabe hasta que el DHCP
    // ha terminado, asi que este es EL sitio para darla. Ademas asi el
    // resumen NO compite con las ~40 lineas del init (que se van hacia
    // arriba en una consola VGA de 50 lineas) y cabe de una vez en pantalla.
    //
    // Los datos se leen de /proc y de /sys (nada supuesto, nada inventado).
    // Si algo no se puede leer, sale "-", nunca un valor falso.
    let mut tarjeta: Vec<(String, String)> = Vec::new();

    // CPU y nucleos
    let cpu = std::fs::read_to_string("/proc/cpuinfo")
        .ok()
        .and_then(|s| {
            s.lines()
                .find(|l| l.starts_with("model name") || l.starts_with("Processor"))
                .and_then(|l| l.split_once(':'))
                .map(|(_, v)| v.trim().to_string())
        })
        .unwrap_or_else(|| "-".into());
    let nucleos = std::fs::read_to_string("/proc/cpuinfo")
        .map(|s| s.lines().filter(|l| l.starts_with("processor")).count())
        .unwrap_or(0);
    tarjeta.push(("CPU".into(), cpu));
    tarjeta.push(("Nucleos".into(), nucleos.to_string()));

    // RAM: total y libre
    let mut ram_tot = 0u64;
    let mut ram_lib = 0u64;
    if let Ok(s) = std::fs::read_to_string("/proc/meminfo") {
        for l in s.lines() {
            if let Some(v) = l.strip_prefix("MemTotal:") {
                ram_tot = v.trim().split_whitespace().next().and_then(|n| n.parse().ok()).unwrap_or(0) / 1024;
            }
            if let Some(v) = l.strip_prefix("MemAvailable:") {
                ram_lib = v.trim().split_whitespace().next().and_then(|n| n.parse().ok()).unwrap_or(0) / 1024;
            }
        }
    }
    tarjeta.push(("RAM".into(), format!("{ram_tot} MB (libres {ram_lib} MB)")));

    // RED: recorrer /sys/class/net. Se separa cable de wifi, y se marca la IP.
    // /sys/class/net/<if>/wireless SOLO existe si es inalambrica: es la
    // deteccion fiable, no el nombre (eth0/wlan0 pueden llamarse de mil formas).
    // La IP de cada interfaz: se lee del kernel por /proc/net/fib_trie (que
    // es el que SIEMPRE esta: /proc/net/route da la ruta, y para la IP local
    // la via fiable es el fichero que deja el init o el propio fib_trie).
    // En su defecto, se mira /proc/net/route para al menos saber si hay ruta.
    fn ip_de(ifn: &str) -> String {
        // 1) lo que dejo el init (fiable: lo escribio udhcpc)
        if let Ok(f) = std::fs::read_to_string("/tmp/lumen-if") {
            if f.trim() == ifn {
                if let Ok(ip) = std::fs::read_to_string("/tmp/lumen-ip") {
                    let ip = ip.trim().to_string();
                    if !ip.is_empty() {
                        return ip;
                    }
                }
            }
        }
        // 2) /proc/net/fib_trie: busca el bloque de esta interfaz. El formato
        //    es: "|-- <ip>\n   /32 host LOCAL ... <ifn>" — se busca hacia atras.
        if let Ok(t) = std::fs::read_to_string("/proc/net/fib_trie") {
            let mut ultima = String::new();
            for l in t.lines() {
                let l = l.trim();
                if let Some(rest) = l.strip_prefix("|-- ") {
                    ultima = rest.trim().to_string();
                }
                if l == ifn && !ultima.is_empty() && ultima != "127.0.0.1" {
                    return ultima;
                }
            }
        }
        String::new()
    }

    let mut cable = String::from("-");
    let mut wifi = String::from("-");
    if let Ok(dir) = std::fs::read_dir("/sys/class/net") {
        for e in dir.flatten() {
            let ifn = e.file_name().to_string_lossy().to_string();
            if ifn == "lo" {
                continue;
            }
            let es_wifi = std::path::Path::new(&format!("/sys/class/net/{ifn}/wireless")).exists();
            let oper = std::fs::read_to_string(format!("/sys/class/net/{ifn}/operstate"))
                .map(|s| s.trim().to_string())
                .unwrap_or_else(|_| "?".into());
            let driver = std::fs::read_link(format!("/sys/class/net/{ifn}/device/driver"))
                .ok()
                .and_then(|p| p.file_name().map(|n| n.to_string_lossy().to_string()))
                .unwrap_or_else(|| "-".into());
            // La IP, si la tiene
            let ip = ip_de(&ifn);
            let mut txt = format!("{ifn}");
            if !driver.is_empty() && driver != "-" {
                txt.push_str(&format!(" [{driver}]"));
            }
            txt.push_str(&format!(" {oper}"));
            if !ip.is_empty() {
                txt.push_str(&format!(" · {ip}"));
            }
            // ⚠️ AQUI FALTABA LO IMPORTANTE (25-sep-2026): si NO tiene IP,
            // se dice TAMBIEN. Antes la interfaz salia igual ("eth0 up") y
            // el resumen parecia correcto aunque no hubiera red — y encima
            // el ESTADO decia "conecta un cable" cuando el cable estaba y
            // el enlace arriba. Ahora se distingue:
            //   "eth0 [r8169] up · 192.168.1.42"  = todo bien
            //   "eth0 [r8169] up · SIN IP"        = hay enlace, falta DHCP
            //   "eth0 [r8169] down"               = sin enlace (cable/PHY)
            if ip.is_empty() {
                if oper == "up" || oper == "unknown" {
                    txt.push_str(" · SIN IP (sin DHCP)");
                } else {
                    txt.push_str(" · SIN ENLACE");
                }
            }
            if es_wifi {
                if wifi == "-" {
                    wifi = txt;
                }
            } else if cable == "-" {
                cable = txt;
            }
        }
    }
    // Las dos lineas de red: se calcula primero si hay cable operativo (con
    // las referencias, ANTES de moverlas al `push`) y luego se mueven.
    // ⚠️ "RED LISTA" SOLO si tiene IP. Antes bastaba con que la interfaz no
    // estuviera "down", y eso hacia que el cuadro dijera "RED LISTA - el nodo
    // puede hablar" con la linea de al lado diciendo "SIN IP (sin DHCP)".
    // Un cuadro que se contradice a si mismo no sirve para diagnosticar.
    let tiene_ip = cable.contains(" · ") && !cable.contains("SIN IP") && !cable.contains("SIN ENLACE");
    let hay_enlace = cable != "-" && !cable.contains("down") && !cable.contains("SIN ENLACE");
    let hay_wifi = wifi != "-";
    let wifi_ip = hay_wifi && wifi.contains(" · ") && !wifi.contains("SIN IP") && !wifi.contains("SIN ENLACE");
    tarjeta.push(("RED CABLE".into(), cable));
    tarjeta.push(("WIFI".into(), wifi));
    // ESTADO: la linea que de verdad importa al arrancar un nodo. Y tiene que
    // coincidir con lo que dicen las dos lineas de arriba, sin contradecirlas.
    tarjeta.push((
        "ESTADO".into(),
        if tiene_ip || wifi_ip {
            "RED LISTA - el nodo puede hablar".to_string()
        } else if hay_enlace {
            "ENLACE SI, SIN IP - el DHCP no respondio".to_string()
        } else if hay_wifi {
            "sin red por cable (hay tarjeta wifi)".to_string()
        } else {
            "SIN RED - conecta un cable".to_string()
        },
    ));

    // Los drivers clave que SE HAN CARGADO (fuente de verdad: /proc/modules)
    let mods = std::fs::read_to_string("/proc/modules").unwrap_or_default();
    let cargados: Vec<&str> = [
        "ath9k", "iwl3945", "iwlmvm", "brcmfmac", "rtl8xxxu", "r8169", "atl1c", "e1000e", "b43",
    ]
    .into_iter()
    .filter(|m| mods.lines().any(|l| l.starts_with(&format!("{m} "))))
    .collect();
    tarjeta.push((
        "DRIVERS".into(),
        if cargados.is_empty() { "-".into() } else { cargados.join(" ") },
    ));
    // Firmware dentro de la imagen (lo que decide el wifi Broadcom/Intel)
    let nfw = std::fs::read_dir("/lib/firmware")
        .map(|d| d.flatten().count())
        .unwrap_or(0);
    tarjeta.push(("FIRMWARE".into(), format!("{nfw} entradas")));
    tarjeta.push((
        "MODULOS".into(),
        format!("{} cargados", mods.lines().count()),
    ));
    // El valor `arranque` (tiempo de puesta en marcha) NO se muestra en la
    // caja: no aporta nada util al arrancar. Se conserva el parametro porque
    // la firma lo recibe de quien llama.
    let _ = arranque;

    let ancho: usize = 58;
    // Las lineas de la caja: el titulo y luego cada par etiqueta/valor.
    let mut lineas: Vec<String> = Vec::new();
    lineas.push("LUMEN · nodo LUMEN M-Light".to_string());
    for (k, v) in &tarjeta {
        lineas.push(format!("{:<11} {}", format!("{k}:"), v));
    }
    // La caja se pinta con el ANCHO FIJO y se recorta/rellena para que los
    // bordes caigan EXACTOS. (Antes: `{:<w$}` con w = ancho-3 dejaba el
    // borde derecho desalineado cuando el valor tenia acentos o el prefijo
    // era largo. Ahora se calcula el ancho visible del texto SIN color.)
    eprintln!("{}", paint(&format!("╭{}╮", "─".repeat(ancho)), C_ACC));
    for l in &lineas {
        let mut t = l.clone();
        // recorte defensivo, contando CARACTERES (no bytes: hay acentos)
        let n = t.chars().count();
        if n > ancho - 2 {
            t = t.chars().take(ancho - 5).collect::<String>() + "...";
        }
        let n = t.chars().count();
        let relleno = (ancho - 2).saturating_sub(n);
        eprintln!(
            "{}",
            paint(&format!("│ {}{}│", t, " ".repeat(relleno)), C_ACC)
        );
    }
    eprintln!("{}", paint(&format!("╰{}╯", "─".repeat(ancho)), C_ACC));
    eprintln!("{}", paint("Natural · /top 1 · /rag <pregunta> · /ayuda · /salir", C_DIM));
    eprintln!("{}", paint("Agentes: /ag · /ag <slug> · /nuevo slug: brief · /voz slug: msg", C_DIM));
    eprintln!("{}", paint("Agencia: si propongo «§HACER: …», responde «sí» y LO EJECUTO yo.", C_DIM));
    let mut carry = VmCarry::default();
    // READ vivo (16-sep-2026): también en el chat — si una rutina ejecutada
    // (p. ej. /m o una propuesta confirmada) hace R, el intérprete bloquea y
    // lee la siguiente línea REAL del usuario (consola web vía pty): la
    // interacción va a ESE read, NO a una llamada nueva al LLM. El lock de
    // stdin se coge por lectura (no se retiene durante la ejecución) para
    // que el host pueda leer en R sin deadlock.
    host.live_stdin = true;
    // F5b: arranque en modo agente (--chat <slug>)
    if let Some(slug) = cfg.chat_agent.as_deref() {
        let slug = slug.to_lowercase();
        if !get_hs(host, "PERSONALITY", &[&slug, "identity"]).trim().is_empty() {
            let src = format!("S ^SESSION(\"chat\",\"mode\")=\"{}\"", m_escape(&slug));
            let r = run_command(host, &mut carry, &src, cfg.gas);
            if let Some(e) = &r.error {
                eprintln!("! {e}");
            } else {
                eprintln!("· arranco en modo agente: «{slug}» (volver: /ag lumen)");
            }
        } else {
            let routing = get_hs(host, "AGENTES", &["routing", &slug]);
            if !routing.is_empty() {
                eprintln!("«{slug}» vive fuera de este nodo — hablale: /voz {slug}: <mensaje>");
            } else {
                eprintln!("no existe «{slug}» aquí — créalo: /nuevo {slug}: <brief>");
            }
        }
    }

// ─────────────────────────────────────────────────────────────────────────────
// 03-oct-2026 · CONSOLA: modo crudo, flechas e historial.
//
// ANTES: se leia con read_line. El terminal esta en modo canonico, asi que
// HACE ECO de lo que tecleas y las flechas se veian como ^[[A (tres bytes
// ESC [ A que pintaba el propio terminal, no nosotros). No habia historial.
//
// AHORA: se pone el terminal en crudo (sin eco, sin canonico) y se lee BYTE a
// byte, para poder actuar sobre las secuencias. Si NO es un terminal (por un
// pipe o por telnet), se usa el camino de siempre: asi nada se rompe.
//
// ⚠️ GUARDA DE TERMIOS: si el proceso muriera con el terminal en crudo, la
// terminal se queda SIN ECO y sin Enter. Por eso la restauracion va en un Drop
// (se ejecuta al salir del ambito, tambien con panic). Es lo que hay que hacer.
// ─────────────────────────────────────────────────────────────────────────────

#[cfg(unix)]
struct TermGuard {
    orig: libc::termios,
}

#[cfg(unix)]
impl Drop for TermGuard {
    fn drop(&mut self) {
        unsafe {
            libc::tcsetattr(0, libc::TCSANOW, &self.orig);
        }
    }
}

/// Pone el terminal en crudo. Devuelve None si no es un terminal (pipe/telnet).
#[cfg(unix)]
fn crudo_on() -> Option<TermGuard> {
    unsafe {
        if libc::isatty(0) != 1 {
            return None;
        }
        let mut t: libc::termios = std::mem::zeroed();
        if libc::tcgetattr(0, &mut t) != 0 {
            return None;
        }
        let orig = t;
        t.c_lflag &= !(libc::ICANON | libc::ECHO);
        t.c_cc[libc::VMIN] = 1;
        t.c_cc[libc::VTIME] = 0;
        if libc::tcsetattr(0, libc::TCSANOW, &t) != 0 {
            return None;
        }
        Some(TermGuard { orig })
    }
}

/// Repinta la linea en curso (prompt + buffer) y vuelve a poner el cursor.
#[cfg(unix)]
fn repinta(prompt: &str, buf: &str, pos: usize) {
    // \r + borrar la linea entera + prompt + buf; luego colocar el cursor.
    eprint!("\r\x1b[2K{}{}", prompt, buf);
    let atras = buf.chars().count().saturating_sub(pos);
    if atras > 0 {
        eprint!("\x1b[{}D", atras);
    }
    std::io::Write::flush(&mut std::io::stderr()).ok();
}

/// Lee una linea con el terminal en crudo: flechas + historial + edicion.
/// Devuelve None si se acaba la entrada (EOF).
#[cfg(unix)]
fn leer_linea_cruda(prompt: &str, hist: &mut Vec<String>) -> Option<String> {
    let _guard = crudo_on();
    let mut stdin = std::io::stdin();
    if _guard.is_none() {
        // Pipe o telnet: camino de siempre, sin secuencias ANSI (pero con prompt,
        // para que el canal no-crudo tambien lo muestre).
        use std::io::Write;
        eprint!("{}", prompt);
        std::io::stderr().flush().ok();
        let mut s = String::new();
        match std::io::BufRead::read_line(&mut stdin.lock(), &mut s) {
            Ok(0) | Err(_) => return None,
            Ok(_) => return Some(s),
        }
    }
    // ⚠️ FIX 04-oct-2026 (la primera letra se la comia): el terminal pasa a crudo
    // AQUI, y el prompt se pinta DESPUES. Antes el prompt se imprimia en modo
    // canonico y luego se ponia crudo -> si tecleabas rapido, la 1a tecla caia en
    // el buffer canonico del kernel (esperando Enter) y no la veiamos.
    // Ahora: (1) crudo, (2) pintar prompt. SIN tcflush (drenaria teclas legitimas).
    {
        use std::io::Write;
        eprint!("{}", paint(prompt, C_ACC));
        std::io::stderr().flush().ok();
    }
    let mut buf: Vec<char> = Vec::new();
    let mut pos = 0usize;
    let mut hpos = hist.len();
    let mut guardada: Vec<char> = Vec::new();
    loop {
        let mut b = [0u8; 1];
        if std::io::Read::read(&mut stdin, &mut b).unwrap_or(0) == 0 {
            eprint!("\r\n");
            return None;
        }
        match b[0] {
            b'\r' | b'\n' => {
                eprint!("\r\n");
                let s: String = buf.iter().collect();
                if !s.trim().is_empty() {
                    hist.push(s.clone());
                }
                return Some(s);
            }
            3 => {
                // Ctrl-C: linea cancelada
                eprint!("^C\r\n");
                return Some(String::new());
            }
            4 => {
                // Ctrl-D: fin
                eprint!("\r\n");
                return None;
            }
            127 | 8 => {
                // Backspace
                if pos > 0 {
                    buf.remove(pos - 1);
                    pos -= 1;
                    repinta(prompt, &buf.iter().collect::<String>(), pos);
                }
            }
            27 => {
                // ESC: puede ser una flecha (ESC [ A/B/C/D)
                let mut s2 = [0u8; 2];
                if std::io::Read::read_exact(&mut stdin, &mut s2).is_err() {
                    continue;
                }
                if s2[0] != b'[' {
                    continue;
                }
                match s2[1] {
                    b'A' => {
                        // arriba: comando anterior
                        if hpos > 0 {
                            if hpos == hist.len() {
                                guardada = buf.clone();
                            }
                            hpos -= 1;
                            buf = hist[hpos].chars().collect();
                            pos = buf.len();
                            repinta(prompt, &buf.iter().collect::<String>(), pos);
                        }
                    }
                    b'B' => {
                        // abajo: siguiente
                        if hpos < hist.len() {
                            hpos += 1;
                            buf = if hpos == hist.len() {
                                guardada.clone()
                            } else {
                                hist[hpos].chars().collect()
                            };
                            pos = buf.len();
                            repinta(prompt, &buf.iter().collect::<String>(), pos);
                        }
                    }
                    b'C' => {
                        // derecha
                        if pos < buf.len() {
                            pos += 1;
                            repinta(prompt, &buf.iter().collect::<String>(), pos);
                        }
                    }
                    b'D' => {
                        // izquierda
                        if pos > 0 {
                            pos -= 1;
                            repinta(prompt, &buf.iter().collect::<String>(), pos);
                        }
                    }
                    b'3' => {
                        // Supr: ESC [ 3 ~
                        let mut s3 = [0u8; 1];
                        let _ = std::io::Read::read_exact(&mut stdin, &mut s3);
                        if pos < buf.len() {
                            buf.remove(pos);
                            repinta(prompt, &buf.iter().collect::<String>(), pos);
                        }
                    }
                    _ => {}
                }
            }
            c if c >= 32 && c < 127 => {
                buf.insert(pos, c as char);
                pos += 1;
                repinta(prompt, &buf.iter().collect::<String>(), pos);
            }
            _ => {}
        }
    }
}

    let mut pending: Option<String> = None;
    let mut saludo_hecho = false;
    let mut hist_cmd: Vec<String> = Vec::new();   // historial de la consola (flechas)
    let mut prompt_txt = String::new();   // se recalcula en cada vuelta
    loop {
        let mode_now = get_hs(host, "SESSION", &["chat", "mode"]);
        if !saludo_hecho {
            saludo_hecho = true;
            // Lo primero de la conversación: saludar por su nombre si ya lo sabemos, o preguntarlo
            // si no (^USUARIO vía %USU). Es lo que convierte «un programa que responde» en «tu nodo».
            chat_exec(host, &mut carry, "D SALUDO^%USU", cfg);
        }
        prompt_txt = if mode_now.trim().is_empty() {
            "» ".to_string()
        } else {
            format!("({}) » ", mode_now.trim())
        };
    
// Fuera de Unix no hay termios: se usa el camino de siempre. Asi el repo
// compila tambien en el host Windows para `cargo check` sin errores.
#[cfg(not(unix))]
fn leer_linea_cruda(_prompt: &str, _hist: &mut Vec<String>) -> Option<String> {
    let mut s = String::new();
    match std::io::stdin().lock().read_line(&mut s) {
        Ok(0) | Err(_) => None,
        Ok(_) => Some(s),
    }
}

    let raw = match leer_linea_cruda(&prompt_txt, &mut hist_cmd) {
            Some(s) => s,
            None => break,
        };
        // Punto seguro: volcar avistamientos del hilo de red antes de responder.
        volcar_nodos(host);
        let line = strip_ansi(&raw);
        let q = line.trim();
        if q.is_empty() {
            continue;
        }
        // ── El humano dice su nombre → apuntarlo (^USUARIO, sobrevive entre sesiones) ──
        if let Some(n) = detectar_nombre(q) {
            chat_exec(host, &mut carry, &format!("D PON^%USU(\"{n}\")"), cfg);
        }
        match q {
            "/salir" | "salir" | "/quit" | "/q" => {
                eprintln!("LUMEN: hasta pronto — el nodo sigue latiendo. ◉");
                break;
            }
            "/ayuda" | "/help" | "?" => {
                eprintln!("  habla normal: «¿cómo veo los procesos?» · «¿qué guardas?» · «¿me conoces?»");
                eprintln!("  TU NOMBRE: dilo («me llamo …») y el nodo lo apunta PARA SIEMPRE (^USUARIO)");
                eprintln!("           /usuario — ver lo que sabe de ti · /usuario borra — olvidarlo");
                eprintln!("  /m <código M> — M directo (uso interno: la web pública lo bloquea) · /salir terminar");
                eprintln!("  /m :save NOMBRE — guarda la rutina editada (^EDIT) y recarga (interno) · :vars · :routines · :q");
                eprintln!("  agentes: /ag (lista) · /ag <slug> (hablar como) · /ag lumen (volver)");
                eprintln!("  si te propongo «§HACER: …» → di «sí» y LO EJECUTO yo; «no» para pasar");
                eprintln!("  /top [n] — %SS del nodo: /top 1 (foto instantánea) · /top (vivo, refresco 2 s)");
                eprintln!("  /log — historial de la sesión paginado (si Shift+PgUp/Dn no responde)");
                eprintln!("  /rag <pregunta> — RAG local (TF-IDF sobre ^RAG, cita fuentes) · /ragidx — indexa la crónica");
                eprintln!("           /nuevo <slug>: <brief> (crear agente) · /voz <slug>: <mensaje> (otra MVM)");
                eprintln!("  gratis primero: ^CONFIG(\"llm_free\") · stats: ^ROUTER(\"stats\") · DS solo excepcional");
                continue;
            }
            "/usuario" | "/quien" => {
                chat_exec(host, &mut carry, "D VER^%USU", cfg);
                continue;
            }
            // /log — el historial de la sesión, PAGINADO (plan B de PgUp/PgDn).
            // 04-oct-2026: Shift+PgUp/PgDn depende de fbcon (que puede ser built-in
            // y no responder). Esta orden es DETERMINISTA: no necesita el framebuffer,
            // pagina con %PAGE y funciona igual en VGA o sobre fbcon.
            "/log" | "/hist" | "/historial" => {
                chat_exec(
                    host,
                    &mut carry,
                    "N %NOPAGE S %NOPAGE=0 D INI^%PAGE D BANNER^%UTL(\"HISTORIAL DE LA SESION\") N K S K=\"\" F  S K=$O(^SESSION(\"chat\",\"hist\",K)) Q:K=\"\"  W \"  \",$G(^SESSION(\"chat\",\"hist\",K)),! D MAS^%PAGE D FIN^%PAGE",
                    cfg,
                );
                continue;
            }
            "/usuario borra" | "/olvidame" => {
                chat_exec(host, &mut carry, "D BORRA^%USU", cfg);
                continue;
            }
            _ => {}
        }
        if q.starts_with('/') {
            pending = None;
        }
        // ── F5: agentes (nodo + ecosistema) ──
        if q == "/ag" || q == "/agentes" {
            chat_exec(host, &mut carry, "D ^%AG", cfg);
            continue;
        }
        if let Some(rest) = q.strip_prefix("/ag ") {
            let slug = rest.trim().to_lowercase();
            if !slug_ok(&slug) {
                eprintln!("uso: /ag <slug> · /ag (lista) · /ag lumen (volver a LUMEN)");
                continue;
            }
            if slug == "lumen" {
                let r = run_command(host, &mut carry, "K ^SESSION(\"chat\",\"mode\")", cfg.gas);
                if let Some(e) = &r.error {
                    eprintln!("! {e}");
                } else {
                    eprintln!("· vuelvo a ser LUMEN");
                }
                continue;
            }
            if !get_hs(host, "PERSONALITY", &[&slug, "identity"]).trim().is_empty() {
                let src = format!("S ^SESSION(\"chat\",\"mode\")=\"{}\"", m_escape(&slug));
                let r = run_command(host, &mut carry, &src, cfg.gas);
                if let Some(e) = &r.error {
                    eprintln!("! {e}");
                } else {
                    eprintln!("· modo agente: «{slug}» (volver: /ag lumen)");
                }
            } else {
                let routing = get_hs(host, "AGENTES", &["routing", &slug]);
                if !routing.is_empty() {
                    eprintln!("«{slug}» vive fuera de este nodo — hablale: /voz {slug}: <mensaje>");
                } else {
                    eprintln!("no existe «{slug}» aquí — créalo: /nuevo {slug}: <brief>");
                }
            }
            continue;
        }
        if let Some(rest) = q.strip_prefix("/nuevo ") {
            let mut hecho = false;
            if let Some((slug, brief)) = rest.split_once(':') {
                let slug = slug.trim().to_lowercase();
                let brief = brief.trim().replace(['\r', '\n'], " ");
                if slug_ok(&slug) && !brief.is_empty() {
                    let src = format!("D ^%NA(\"{}\",\"{}\")", m_escape(&slug), m_escape(&brief));
                    eprintln!("· creando agente «{slug}» (identidad via %MR gratis)…");
                    chat_exec(host, &mut carry, &src, cfg);
                    hecho = true;
                }
            }
            if !hecho {
                eprintln!("uso: /nuevo <slug>: <brief>   (ej: /nuevo vigia: vigila la salud del nodo)");
            }
            continue;
        }
        if let Some(rest) = q.strip_prefix("/voz ") {
            let mut hecho = false;
            if let Some((slug, msg)) = rest.split_once(':') {
                let slug = slug.trim().to_lowercase();
                let msg = msg.trim().replace(['\r', '\n'], " ");
                if slug_ok(&slug) && !msg.is_empty() {
                    let src = format!("D ^%AV(\"{}\",\"{}\")", m_escape(&slug), m_escape(&msg));
                    eprintln!("· voz prestada: «{slug}» piensa (via hub)…");
                    chat_exec(host, &mut carry, &src, cfg);
                    hecho = true;
                }
            }
            if !hecho {
                eprintln!("uso: /voz <slug>: <mensaje>   (ej: /voz porto: hola desde el nodo NAS)");
            }
            continue;
        }
        if q.starts_with(':') {
            // meta-comandos directos desde la consola (16-sep-2026): :save N, :vars…
            if let Meta::Quit = handle_meta(q, host, cfg, arranque, &mut carry) {
                break;
            }
            continue;
        }
        if let Some(cmd) = q.strip_prefix("/m ") {
            // 16-sep-2026: los meta-comandos `:` (:save, :vars, :q…) también van
            // por /m — antes «:save N» caía al evaluador M (undefined variable).
            if cmd.trim_start().starts_with(':') {
                if let Meta::Quit = handle_meta(cmd, host, cfg, arranque, &mut carry) {
                    break;
                }
                continue;
            }
            let r = run_command(host, &mut carry, cmd, cfg.gas);
            print!("{}", r.output);
            // Fix tty (14-sep-2026): flush tras /m — sin esto el resultado se
            // queda en el buffer de línea de stdout (invisible en pty).
            std::io::stdout().flush().ok();
            if let Some(e) = &r.error {
                eprintln!("! {e}");
            }
            continue;
        }
        // ── F6: /top [n] — %SS vivo (refresco 2 s; limpia pantalla en tty) ──
        if q == "/top" || q.starts_with("/top ") {
            pending = None;
            let n: u32 = q.split_whitespace().nth(1).and_then(|s| s.parse().ok()).unwrap_or(0);
            let reps = if n == 0 { 15 } else { n.min(300) };
            eprintln!(
                "{}",
                paint(&format!("· /top vivo — {reps} refrescos (2 s) · Ctrl-C para salir"), C_DIM)
            );
            for i in 1..=reps {
                if tui() {
                    print!("\x1b[2J\x1b[H");
                } else {
                    eprintln!("── refresco {i}/{reps} ──");
                }
                let r = run_command(host, &mut carry, "D ^%SS W !", cfg.gas);
                print!("{}", r.output);
                std::io::stdout().flush().ok();
                if let Some(e) = &r.error {
                    eprintln!("! {e}");
                    break;
                }
                if i < reps {
                    std::thread::sleep(std::time::Duration::from_millis(2000));
                }
            }
            continue;
        }
        // ── F7: /rag <pregunta> — RAG local (TF-IDF ^RAG + %MR gratis, cita fuentes) ──
        if let Some(pr) = q.strip_prefix("/rag ") {
            let pr = pr.trim();
            if !pr.is_empty() {
                let src = format!("D ^%RAG(\"{}\")", m_escape(pr));
                chat_exec(host, &mut carry, &src, cfg);
            } else {
                eprintln!("uso: /rag <pregunta>   (ej: /rag ¿qué dice la crónica del hub?)");
            }
            continue;
        }
        if q == "/ragidx" {
            chat_exec(host, &mut carry, "D RAGIDX^%RAG(\"CRONICA\")", cfg);
            continue;
        }
        // ── F5c: propuesta pendiente («¿lo hago?») ──
        if let Some(cmd) = pending.take() {
            let lq = q.to_lowercase();
            let lq1 = lq.trim_end_matches(['.', '!', ',', '¡', '¿', '?', ' ']).trim();
            let es_si = ["sí", "si", "s", "dale", "hazlo", "hazla", "claro", "ok", "vale", "adelante", "venga", "yes", "confirmo", "por supuesto"]
                .iter()
                .any(|w| lq1 == *w || lq1.starts_with(&format!("{w} ")) || lq1.starts_with(&format!("{w},")) || lq1.starts_with(&format!("{w}:")));
            let es_no = ["no", "nop", "nel", "espera", "luego", "ahora no"]
                .iter()
                .any(|w| lq1 == *w || lq1.starts_with(&format!("{w} ")) || lq1.starts_with(&format!("{w},")));
            if es_si && !es_no {
                eprintln!("  {} {}", paint("⏺", C_ACC), paint(&format!("hacer: {cmd}"), C_BOLD));
                // si el modelo propuso una expresión suelta ($DEVICE…), envolver
                // en W …,! para que el resultado se vea
                let full = if cmd.trim_start().starts_with('$') {
                    format!("W {},!", cmd)
                } else {
                    cmd.clone()
                };
                let r = run_command(host, &mut carry, &full, cfg.gas);
                let salida = if let Some(e) = &r.error {
                    eprintln!("! {e}");
                    format!("ERROR: {e}")
                } else {
                    let s = r.output.trim().to_string();
                    let nlines = s.lines().count();
                    for (i, l) in s.lines().enumerate() {
                        if i >= 8 {
                            eprintln!("  {} … (+{} líneas)", paint("⎿", C_DIM), nlines - 8);
                            break;
                        }
                        eprintln!("  {} {}", paint("⎿", C_DIM), paint(l, C_DIM));
                    }
                    s
                };
                let salida_1l = salida.replace(['\n', '\r'], " / ");
                let salida_corta: String = salida_1l.chars().take(800).collect();
                let sys2 = build_system(host);
                let src2 = format!(
                    "S ^QUIET(\"mr\")=1 D ^%MR(\"Acabas de ejecutar el comando {} para el humano; RESULTADO REAL: «{}». Cuéntaselo en tu voz, breve y directo; no propongas nada más y no escribas §HACER.\",\"{}\") K ^QUIET(\"mr\") W $G(^ROUTER(\"ultima\",\"texto\")),!",
                    m_escape(&cmd),
                    m_escape(&salida_corta),
                    m_escape(&sys2)
                );
                let sp2 = spinner_start("lo cuento");
                let r2 = run_command(host, &mut carry, &src2, cfg.gas);
                spinner_end(sp2);
                let (vis2, _) = extract_hacer(&r2.output);
                answer(&vis2);
                if let Some(e) = &r2.error {
                    eprintln!("! {e}");
                }
                continue;
            }
            if es_no && !es_si {
                eprintln!("· vale, no lo hago. Cuando quieras.");
                continue;
            }
            // ni sí ni no → descarto la propuesta y sigo con el mensaje
        }
        // consulta natural → LUMEN vía %MR (gratis primero; DS excepcional).
        // %MR es silencioso con ^QUIET("mr") y deja el texto en ^ROUTER.
        // F4/F5 (16-sep-2026): si el modo activo es una personalidad del canon,
        // se le inyectan DOS bloques recuperados: SUS FRASES textuales
        // (^RAG VOCES:<slug>) y SUS PÁGINAS (^RAG filtrado por sus libros).
        // Así responde desde los libros, cita capítulos y puede razonar sobre
        // lo que dijo. Sin voz/alcance (LUMEN por defecto) no cambia nada.
        let mut sys = build_system(host);
        let modo_alc = get_hs(host, "SESSION", &["chat", "mode"]).trim().to_string();
        if !modo_alc.is_empty() {
            let voz = get_hs(host, "PERSONALITY", &[&modo_alc, "voz"]).trim().to_string();
            if !voz.is_empty() {
                let src_voz = format!(
                    "W $DEVICE(\"rag:query\",\"{}\",\"RAG\",6,\"{}\")",
                    m_escape(q),
                    m_escape(&voz)
                );
                let rv = run_command(host, &mut carry, &src_voz, cfg.gas);
                let ctxv = rv.output.trim().to_string();
                if rv.error.is_none() && !ctxv.is_empty() {
                    sys = format!(
                        "{sys}\n\nFRASES TUYAS EN LOS LIBROS (textuales: hablas TÚ en ellas — usa «yo»; cita el [id] y puedes interpretarlas y razonar sobre ellas):\n{ctxv}"
                    );
                }
            }
            let alc = get_hs(host, "PERSONALITY", &[&modo_alc, "alcance"]).trim().to_string();
            if !alc.is_empty() {
                let src_rag = format!(
                    "W $DEVICE(\"rag:query\",\"{}\",\"RAG\",4,\"{}\")",
                    m_escape(q),
                    m_escape(&alc)
                );
                let rr = run_command(host, &mut carry, &src_rag, cfg.gas);
                let ctx = rr.output.trim().to_string();
                if rr.error.is_none() && !ctx.is_empty() {
                    sys = format!(
                        "{sys}\n\nTUS PÁGINAS (pasajes reales de los libros en los que apareces; úsalos para datos del canon y cita el [id]; si algo no está aquí, di que eso no está en tus páginas):\n{ctx}"
                    );
                }
            }
        } else {
            // F8d+ (16-sep-2026): LENTE de libro para LUMEN (sin persona activa).
            // El frontend de /consola manda `lente` (filtros ^RAG, p.ej.
            // "V10-EL-PRISMA"); aquí se inyectan esas páginas para que responda
            // solo desde ese alcance. Con persona activa, manda la persona.
            // OJO: el host de Rust no lee a través del backend → ^SESSION puede
            // NO estar en su mapa si nadie lo tocó aún en este proceso; se lee
            // vía M ($G dispara la carga), igual que hace %MR con el modo.
            let lente = run_command(host, &mut carry, "W $G(^SESSION(\"chat\",\"lente\"))", cfg.gas)
                .output
                .trim()
                .to_string();
            if !lente.is_empty() {
                let src_lente = format!(
                    "W $DEVICE(\"rag:query\",\"{}\",\"RAG\",5,\"{}\")",
                    m_escape(q),
                    m_escape(&lente)
                );
                let rl = run_command(host, &mut carry, &src_lente, cfg.gas);
                let ctl = rl.output.trim().to_string();
                if rl.error.is_none() && !ctl.is_empty() {
                    sys = format!(
                        "{sys}\n\nLENTE ACTIVA — «{lente}»: responde apoyándote en estas páginas REALES del libro (cita el [id]); si algo no está aquí, di que no está en este alcance:\n{ctl}"
                    );
                }
            }
        }
        // F8d++ (17-sep-2026): ARRASTRAR CONTEXTO — las últimas interacciones de
        // la sesión (ventana de 6 entradas U:/L:, 1500 chars) van delante de la
        // pregunta. Se guardan tras responder (abajo).
        let hist = run_command(
            host,
            &mut carry,
            "S h=\"\",i=$G(^SESSION(\"chat\",\"hist\",\"n\"))-5 F  S i=$O(^SESSION(\"chat\",\"hist\",i)) Q:i=\"\"  Q:+i=0  S h=h_^SESSION(\"chat\",\"hist\",i)_$C(10)  W h",
            cfg.gas,
        )
        .output
        .trim()
        .to_string();
        let hist: String = if hist.chars().count() > 1500 {
            hist.chars().skip(hist.chars().count() - 1500).collect()
        } else {
            hist
        };
        let q_full = if hist.is_empty() {
            q.to_string()
        } else {
            format!("Conversación reciente (continúa el hilo, no repitas saludos):\n{hist}\n— ahora dice: {q}")
        };
        // ── MOTOR DE RESPUESTA: %AGENTE (con tools) o %MR (llm:call plano) ──
        // 04-oct-2026 (revision DISENO-4): si el agente tiene un catalogo de tools
        // (^PERSONALITY(mode,"tools") distinto de full/off), responder con %MR
        // seria INCOHERENTE: el prompt le ofrece tools que no puede usar. En ese
        // caso se usa el BUCLE %AGENTE (el LLM LLAMA las tools y ve los resultados).
        let tools_ref_now = if mode_now.trim().is_empty() {
            String::new()
        } else {
            get_hs(host, "PERSONALITY", &[mode_now.trim(), "tools"]).trim().to_string()
        };
        let usar_agente = !tools_ref_now.is_empty()
            && tools_ref_now != "full"
            && tools_ref_now != "off";
        let src = if usar_agente {
            // %AGENTE mantiene su propio historial de tool-calling; le pasamos la
            // pregunta (con el hilo reciente) y la ref del catalogo.
            format!(
                "W $$CORRE^%AGENTE(\"{}\",\"{}\")",
                m_escape(&q_full),
                m_escape(&tools_ref_now)
            )
        } else {
            format!(
                "S ^QUIET(\"mr\")=1 D ^%MR(\"{}\",\"{}\") K ^QUIET(\"mr\") W $G(^ROUTER(\"ultima\",\"texto\")),!",
                m_escape(&q_full),
                m_escape(&sys)
            )
        };
        let nombre = if mode_now.trim().is_empty() { "LUMEN".to_string() } else { mode_now.trim().to_string() };
        let sp = spinner_start(&format!("{nombre} piensa (gratis)"));
        let t = Instant::now();
        let r = run_command(host, &mut carry, &src, cfg.gas);
        spinner_end(sp);
        let (visible, prop) = extract_hacer(&r.output);
        answer(&visible);
        // F8d++ (17-sep-2026): guardar el turno en el historial de la sesión
        // (U: lo que dijo el humano · L: la respuesta; se poda a las últimas 6).
        let mut ans_h: String = visible.replace(['\n', '\r'], " ");
        if ans_h.chars().count() > 400 {
            ans_h = ans_h.chars().take(400).collect();
        }
        let src_h = format!(
            "S n=$I(^SESSION(\"chat\",\"hist\",\"n\")) S ^SESSION(\"chat\",\"hist\",n)=\"U: {}\" S n=$I(^SESSION(\"chat\",\"hist\",\"n\")) S ^SESSION(\"chat\",\"hist\",n)=\"L: {}\" S k=\"\" F  S k=$O(^SESSION(\"chat\",\"hist\",k)) Q:k=\"\"  Q:+k=0  K:k<n-5 ^SESSION(\"chat\",\"hist\",k)",
            m_escape(q),
            m_escape(&ans_h)
        );
        let _ = run_command(host, &mut carry, &src_h, cfg.gas);
        if let Some(e) = &r.error {
            eprintln!("! {e}");
        }
        eprintln!("  · {:.1} ms · via ^ROUTER(\"ultima\")", ms(t));
        if let Some(c) = prop {
            eprintln!("  {} {}", paint("⏺", C_ACC), paint(&format!("propongo: {c}"), C_BOLD));
            eprintln!("  {}", paint("¿lo hago? → di «sí» (o «no»)", C_DIM));
            pending = Some(c);
        }
        if cfg.mem {
            eprintln!("[pico RSS: {}]", fmt_mem(peak_rss_mb()));
        }
    }
}

// ── F9: cron interno — el nodo ejecuta sus propios jobs ^CRON ──────────
// Registro: ^CRON(id,"m")=código M · ("cada")=segundos · ("on")=1/0
//           ("ultimo")=epoch · ("ultimo_h")=$H · ("estado")="ok · Nms"/"fail · …"
// Historial: ^CRONLOG(epoch,id)=estado · Runner: ^CRONX("tick"/"modo"/"arranque")

fn epoch_now() -> i64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0)
}

fn cron_get(host: &MemoryHost, id: &str, campo: &str) -> String {
    let subs = vec![
        Subscript::String(id.to_string()),
        Subscript::String(campo.to_string()),
    ];
    host.get("CRON", &subs)
        .ok()
        .flatten()
        .map(|v| v.as_string())
        .unwrap_or_default()
}

fn cron_put(host: &mut MemoryHost, id: &str, campo: &str, valor: String) {
    host_set(host, "CRON", &[id, campo], valor);
}

/// OJO (16-sep-2026): escribir SIEMPRE vía Host::set — actualiza el BTreeMap
/// y hace write-through a SQLite. Un `host.values.insert` directo se queda
/// solo en memoria y se pierde al salir del proceso (bug cazado en E2E).
fn host_set(host: &mut MemoryHost, ns: &str, subs: &[&str], valor: String) {
    let subs: Vec<Subscript> = subs
        .iter()
        .map(|s| Subscript::String((*s).to_string()))
        .collect();
    let _ = host.set(ns, &subs, Value::cadena(valor));
}

// ── Latido de red: identidad, volcado a ^NODOS y poda ──────────────────

/// Identidad de este nodo en la red. MISMO orden que `$$MIID^%NLAN`:
/// `^CONFIG("nodo_id")` (lo que tú decides) > nombre del nodo > hostname.
///
/// Ojo: `^SYSINFO("nodo")` es un global DERIVADO del host — escribir en él no
/// cambia nada (medido 2026-12-07: `S ^SYSINFO("nodo")="SYS-B"` y sigue
/// devolviendo el nombre de la máquina). Por eso la identidad propia se guarda
/// en `^CONFIG("nodo_id")`, que sí persiste.
fn identidad_nodo(host: &MemoryHost) -> String {
    let leer = |ns: &str, sub: &str| -> String {
        host.get(ns, &[Subscript::String(sub.to_string())])
            .ok()
            .flatten()
            .map(|v| v.as_string().trim().to_string())
            .unwrap_or_default()
    };
    let id = leer("CONFIG", "nodo_id");
    if !id.is_empty() {
        return id;
    }
    let nombre = leer("CONFIG", "nombre_nodo");
    if !nombre.is_empty() {
        return nombre;
    }
    let sys = leer("SYS", "NODO");
    if !sys.is_empty() {
        return sys;
    }
    nombre_de_la_maquina()
}

/// Vuelca en `^NODOS` lo que el hilo de red haya visto y PODA los que ya no
/// laten. Devuelve cuántos nodos nuevos aparecieron.
///
/// Se llama solo desde el hilo principal: el host (PDB) no es seguro entre
/// hilos. El hilo de latido nunca toca la PDB.
///
/// La poda es lo que evita el fallo silencioso más feo: sin ella un nodo
/// apagado sigue «presente» para siempre y el mapa de la red miente. Umbral en
/// `^CONFIG("lan_poda")` segundos (def. 300 = 5 min, 15 latidos perdidos).
pub(crate) fn volcar_nodos(host: &mut MemoryHost) -> usize {
    let avistamientos = net::drenar();
    let yo = identidad_nodo(host);
    let ahora = epoch_now();
    // La confianza la decide ^FLOTA (ADR-003): la firma prueba la clave, el
    // registro prueba la flota. Se lee una vez por volcado.
    let registro = lumen_nodo_lib::host_mvm::registro_de_flota(host);
    let mut nuevos = 0usize;

    for r in &avistamientos {
        let a = &r.anuncio;
        let id = if a.id.trim().is_empty() {
            r.origen.ip().to_string()
        } else {
            a.id.clone()
        };
        if id == yo {
            continue; // un nodo no se apunta a sí mismo
        }
        // ¿Ya lo teníamos? Se mira `visto` y no el nodo padre: en MVM un nodo
        // con hijos puede no tener valor propio, y entonces «existe» mentiría.
        let ya = host
            .get(
                "NODOS",
                &[
                    Subscript::String(id.clone()),
                    Subscript::String("visto".to_string()),
                ],
            )
            .ok()
            .flatten()
            .is_some();
        if !ya {
            nuevos += 1;
        }
        let conf = registro.contiene_clave(&a.clave_hex());
        // La IP de ORIGEN es la que no se puede falsear; la del payload es una
        // pista que puede mentir o delatar un NAT.
        host_set(host, "NODOS", &[&id, "ip"], r.origen.ip().to_string());
        host_set(host, "NODOS", &[&id, "port"], a.puerto.to_string());
        host_set(host, "NODOS", &[&id, "ver"], format!("{}.{}", 0, 0));
        host_set(host, "NODOS", &[&id, "host"], id.clone());
        host_set(host, "NODOS", &[&id, "cap"], a.cap.to_string());
        host_set(host, "NODOS", &[&id, "cap_txt"], lumen_nodo_lib::anuncio::cap::lista(a.cap));
        host_set(host, "NODOS", &[&id, "clave"], a.clave_hex());
        host_set(host, "NODOS", &[&id, "confianza"], if conf { "si".to_string() } else { "no".to_string() });
        host_set(host, "NODOS", &[&id, "seq"], a.seq.to_string());
        host_set(host, "NODOS", &[&id, "ts"], a.ts.to_string());
        host_set(host, "NODOS", &[&id, "visto"], ahora.to_string());
    }

    // ── Poda ──
    let poda: i64 = host
        .get("CONFIG", &[Subscript::String("lan_poda".to_string())])
        .ok()
        .flatten()
        .map(|v| v.as_string())
        .and_then(|s| s.trim().parse::<i64>().ok())
        .unwrap_or(300)
        .clamp(30, 86_400);
    // Poda. Por `$ORDER` y no por `entries()`: esto corre en cada tick del cron
    // y `entries()` en LMDB recorría la base entera (ver `hijos()`).
    let mut muertos: Vec<String> = Vec::new();
    for id in hijos(host, "NODOS", 1024) {
        let visto: i64 = host
            .get("NODOS", &[Subscript::String(id.clone()), Subscript::String("visto".into())])
            .ok()
            .flatten()
            .map(|v| v.as_string())
            .and_then(|s| s.trim().parse::<i64>().ok())
            .unwrap_or(0);
        if visto > 0 && ahora - visto > poda {
            muertos.push(id);
        }
    }
    for id in muertos {
        for campo in [
            "ip", "port", "ver", "host", "visto", "cap", "cap_txt", "clave", "confianza", "seq",
            "ts",
        ] {
            let _ = host.kill("NODOS", &[
                Subscript::String(id.clone()),
                Subscript::String(campo.to_string()),
            ]);
        }
        let _ = host.kill("NODOS", &[Subscript::String(id.clone())]);
        if std::env::var("LUMEN_LAN_DEBUG").is_ok() {
            eprintln!("[lan] podado {id} (sin latido)");
        }
    }
    nuevos
}


/// Hijos de primer nivel de un namespace, vía `$ORDER`.
///
/// NO usar `host.entries()` para esto: en LMDB hace `entries_raw()`, que
/// **recorre la base entera** y la materializa en un Vec. El bucle de cron lo
/// hacía dos veces por tick (aquí y en `volcar_nodos`) cada 30 s: con una PDB
/// de 76 MB son ~5 MB/s de lectura continua. Medido en neferu el 9-dic-2026:
/// 327 GB leídos en 5 días y la NAS con 74 % de iowait.
fn hijos(host: &MemoryHost, ns: &str, tope: usize) -> Vec<String> {
    let mut out = Vec::with_capacity(8);
    let mut cur: Option<Subscript> = None;
    for _ in 0..tope {
        match host.order(ns, &[], cur.as_ref(), 1) {
            Ok(Some(next)) => {
                out.push(sub_str(&next));
                cur = Some(next);
            }
            _ => break,
        }
    }
    out
}

fn run_cron(host: &mut MemoryHost, cfg: &Config, bucle: bool) {
    let mut carry = VmCarry::default();
    // ^CONFIG("cron_tick") — segundos entre revisiones (5..3600, por defecto 30)
    let tick = host
        .get("CONFIG", &[Subscript::String("cron_tick".to_string())])
        .ok()
        .flatten()
        .map(|v| v.as_string())
        .and_then(|s| s.trim().parse::<i64>().ok())
        .unwrap_or(30)
        .clamp(5, 3600) as u64;

    // Siembra automática la primera vez (nodo recién instalado → late solo).
    // Se mira con `$ORDER` y no con `entries()`: en LMDB `entries()` recorre la
    // base entera (76 MB en neferu) y esto corre en cada arranque del cron.
    let hay_jobs = !hijos(host, "CRON", 1).is_empty();
    if !hay_jobs {
        eprintln!("[cron] ^CRON vacío — siembra automática (latido/salud/cronica)");
        let _ = run_command(host, &mut carry, "D ^%CRON(\"seed\")", cfg.gas);
    }
    let modo = if bucle { "cron" } else { "cron-once" };
    host_set(host, "CRONX", &["modo"], modo.to_string());
    host_set(host, "CRONX", &["arranque"], epoch_now().to_string());
    eprintln!(
        "[cron] {} · tick {}s · pdb {}",
        if bucle {
            "bucle residente"
        } else {
            "once (vencidos y sale)"
        },
        tick,
        cfg.pdb.clone().unwrap_or_else(|| "— (RAM)".into())
    );

    loop {
        let now = epoch_now();
        host_set(host, "CRONX", &["tick"], now.to_string());
        // Volcar avistamientos del hilo de red (punto seguro del hilo principal).
        volcar_nodos(host);
        // ids de jobs = primer nivel de ^CRON. Por `$ORDER`, no por `entries()`:
        // ver el comentario de `hijos()` — escanear la base cada 30 s hunde la NAS.
        let mut jobs: Vec<String> = hijos(host, "CRON", 512);
        jobs.sort();
        jobs.dedup();

        let mut n_run = 0usize;
        for id in jobs {
            if cron_get(host, &id, "on") == "0" {
                continue;
            }
            let cada: i64 = cron_get(host, &id, "cada").trim().parse().unwrap_or(0);
            if cada <= 0 {
                continue;
            }
            let ultimo: i64 = cron_get(host, &id, "ultimo").trim().parse().unwrap_or(0);
            if ultimo > 0 && ultimo + cada > now {
                continue; // aún no toca (el catch-up sale gratis: si estuvo
                          // apagado, ultimo+cada ya venció → corre una vez)
            }
            let src = cron_get(host, &id, "m");
            if src.trim().is_empty() {
                continue;
            }
            n_run += 1;
            let t = Instant::now();
            let r = run_command(host, &mut carry, &src, cfg.gas);
            let estado = match &r.error {
                Some(e) => {
                    let corto: String = e.chars().take(90).collect();
                    format!("fail · {corto}")
                }
                None => format!("ok · {:.0}ms", ms(t)),
            };
            eprintln!("[cron] {id} → {estado}");
            let out = r.output.trim();
            if !out.is_empty() {
                println!("{out}");
            }
            cron_put(host, &id, "ultimo", now.to_string());
            cron_put(host, &id, "ultimo_h", horolog_now());
            cron_put(host, &id, "estado", estado.clone());
            host_set(host, "CRONLOG", &[now.to_string().as_str(), id.as_str()], estado);
        }
        if !bucle {
            eprintln!("[cron] once: {n_run} job(s) ejecutado(s)");
            return;
        }
        // pausa hasta el siguiente tick (reloj monótono por vueltas; los
        // jobs async usan su propio presupuesto dentro de run_command)
        std::thread::sleep(std::time::Duration::from_secs(tick));
    }
}

fn repl(host: &mut MemoryHost, cfg: &Config, arranque: &str) {
    eprintln!(
        "lumen-mvm — LUMEN M-Light {} · v{}",
        VM_VERSION,
        env!("CARGO_PKG_VERSION")
    );
    match &cfg.pdb {
        Some(p) => eprintln!("[pdb: {p}]"),
        None => eprintln!("[pdb: — (globals en RAM, sin persistencia)]"),
    }
    print_info(host);
    eprintln!("[:help para ayuda (:? o -?) · :q para salir · D ^%G utilidades]");
    seed_sysinfo(host, cfg, arranque);
    let mut carry = VmCarry::default();
    // R/READ vivo (14-sep-2026): en el REPL, si el programa hace R, lee la
    // siguiente línea real del usuario (consola web vía pty, o SSH).
    // OJO: Stdin usa un Mutex NO reentrante → el lock se coge POR ITERACIÓN
    // (no se mantiene durante la ejecución) para que el host pueda leer en R.
    host.live_stdin = true;
    loop {
        // Punto seguro: volcar lo que el hilo de red haya visto (no hace E/S
        // de red aquí, solo escribe en la PDB).
        volcar_nodos(host);
        eprint!("mvm> ");
        std::io::stderr().flush().ok();
        let mut raw = String::new();
        match std::io::stdin().lock().read_line(&mut raw) {
            Ok(0) => break,
            Ok(_) => {}
            Err(_) => break,
        }
        let cleaned = strip_ansi(&raw);
        let line = cleaned.trim();
        if line.is_empty() {
            continue;
        }
        match handle_meta(line, host, cfg, arranque, &mut carry) {
            Meta::Quit => break,
            Meta::Done => continue,
            Meta::No => {}
        }
        seed_sysinfo(host, cfg, arranque); // refresco: %SS/%GD ven el estado actual
        let t = Instant::now();
        let r = run_command(host, &mut carry, line, cfg.gas);
        print!("{}", r.output);
        std::io::stdout().flush().ok();
        if let Some(e) = &r.error {
            eprintln!("! {e}");
        }
        let extra = if r.slices > 1 {
            format!(" · {} slices", r.slices)
        } else {
            String::new()
        };
        if r.gas_agotado {
            eprintln!(
                "! gas agotado: el comando NO ha terminado ({} rebanadas). Es un estado a medias; sube --gas o parte la rutina en trozos.",
                r.slices
            );
        }
        eprintln!("[{} · {:.1} ms{extra}]", status_str(&r.exec), ms(t));
    }
    eprintln!("[pico RSS final: {}]", fmt_mem(peak_rss_mb()));
}

/// Arranca el latido de red para los modos RESIDENTES (chat, cron, serve, repl).
///
/// No se arranca en `-e` (proceso efímero: no le da tiempo a nada) ni cuando
/// `LUMEN_LAN=0`, que es la válvula para aislar un nodo en pruebas.
fn arrancar_latido(host: &MemoryHost, cfg: &Config) {
    if std::env::var("LUMEN_LAN")
        .map(|v| v.trim() == "0")
        .unwrap_or(false)
    {
        return;
    }
    // Sólo anuncia el proceso de LARGA VIDA (`--serve`). Si `-e`, `--cron` o
    // `--chat` anunciaran también, compartirían `clave.key` y sus `seq` se
    // pisarían: el par descartaría los anuncios alternos como replay.
    if !cfg.serve {
        return;
    }
    let _ = net::arrancar(host, cfg.port);
}

fn main() {
    // JIT experimental M→Rust: desactivado por defecto en el nodo (ver
    // compilation.rs). En NAS/edge no hay toolchain ni workspace; `--jit` lo
    // reactiva para experimentos en equipos con cargo.
    // ARMv7 soft-float: minreq 3/rustls 0.23 puede seleccionar aws-lc-rs y
    // abortar en el CPU de la NAS. El binario histórico usaba ring; lo fijamos
    // como proveedor TLS explícito.
    let _ = rustls::crypto::ring::default_provider().install_default();
    std::env::set_var("MVM_NO_JIT", "1");
    let (cfg, file) = match parse_args() {
        Ok(v) => v,
        Err(e) => {
            eprintln!("error: {e}");
            eprint!("{}", usage());
            std::process::exit(2);
        }
    };

    let mut host = match load_host(&cfg) {
        Ok(h) => h,
        Err(e) => {
            eprintln!("error: {e}");
            std::process::exit(1);
        }
    };

    // Instrumento de diagnostico (12-dic-2026): dejar escrito QUE base y con QUE
    // cwd abrio el proceso. Sin esto, «el nodo no ve la escritura» es
    // indistinguible de «el nodo abrio otro fichero».
    if let Some(p) = &cfg.pdb {
        let cwd = std::env::current_dir()
            .map(|d| d.display().to_string())
            .unwrap_or_else(|_| "?".to_string());
        let canon = std::fs::canonicalize(p)
            .map(|d| d.display().to_string())
            .unwrap_or_else(|_| p.clone());
        let marca = format!(
            "p={p} | canon={canon} | cwd={cwd} | pid={} | serve={}",
            std::process::id(),
            cfg.serve
        );
        let clave = vec![Subscript::String("arranque".to_string())];
        let _ = host.set("SYSINFO", &clave, Value::cadena(marca));
        // El sello de ^SYSINFO puede quedar tapado por el overlay de lectura de
        // ese namespace, asi que la ruta se publica tambien por entorno: lo lee
        // la herramienta pdb_stat y no depende de ninguna cache.
        std::env::set_var("LUMEN_PDB_ABIERTO", &canon);
    }

    // --recargar-rutinas: relee los `.m` de DISCO y los vuelca a ^RUTINAS
    // (upsert). No basta con volcar memoria: la PDB ya tapó los ficheros.
    // Solo hay que decirlo y salir: no arranca servidor ni intérprete.
    if cfg.recargar_rutinas {
        let n = volcar_ficheros_a_pdb(&mut host, &cfg.routines);
        match &cfg.pdb {
            Some(p) => println!("[{n} rutina(s) de FICHERO volcadas a ^RUTINAS · {p}]"),
            None => println!("[sin -p: las rutinas no se han guardado en ninguna PDB]"),
        }
        std::process::exit(0);
    }

    let arranque = arranque_horolog();

    let file_src = match &file {
        Some(p) => match std::fs::read_to_string(p) {
            Ok(s) => Some(s),
            Err(e) => {
                let name = p
                    .file_name()
                    .and_then(|s| s.to_str())
                    .unwrap_or("")
                    .to_lowercase();
                if name.ends_with(".db") || name.ends_with(".sqlite") {
                    eprintln!(
                        "error: '{}' parece una PDB SQLite — usa: lumen-mvm -p {}",
                        p.display(),
                        p.display()
                    );
                } else {
                    eprintln!("error leyendo {}: {e}", p.display());
                }
                eprintln!("(ayuda: lumen-mvm -?)");
                std::process::exit(1);
            }
        },
        None => None,
    };

    if let Some(src) = cfg.exec.clone().or(file_src) {
        seed_sysinfo(&mut host, &cfg, &arranque);
        // R/READ: si el código lee (R) y stdin NO es terminal, precargar sus
        // líneas en el host (p.ej. `echo HOLA | lumen-mvm -e 'R X W X'`).
        if source_reads_stdin(&src) {
            preload_stdin(&mut host);
        }
        let mut carry = VmCarry::default();
        let t = Instant::now();
        let r = run_command(&mut host, &mut carry, &src, cfg.gas);
        print!("{}", r.output);
        if let Some(e) = &r.error {
            eprintln!("! {e}");
        }
        let extra = if r.slices > 1 {
            format!(" · {} slices", r.slices)
        } else {
            String::new()
        };
        if r.gas_agotado {
            eprintln!(
                "! gas agotado: el comando NO ha terminado ({} rebanadas). Es un estado a medias; sube --gas o parte la rutina en trozos.",
                r.slices
            );
        }
        eprintln!("[{} · {:.1} ms{}]", status_str(&r.exec), ms(t), extra);
        if cfg.mem {
            eprintln!("[pico RSS: {}]", fmt_mem(peak_rss_mb()));
        }
        if r.exec == Execution::Error {
            std::process::exit(1);
        }
        return; // drop(host): cierra SQLite limpiamente (checkpoint WAL)
    }

    if cfg.cron {
        seed_sysinfo(&mut host, &cfg, &arranque);
        arrancar_latido(&host, &cfg);
        run_cron(&mut host, &cfg, !cfg.cron_once);
        return;
    }

    if cfg.chat {
        seed_sysinfo(&mut host, &cfg, &arranque);
        arrancar_latido(&host, &cfg);
        run_chat(&mut host, &cfg, &arranque);
        return;
    }

    if cfg.serve {
        seed_sysinfo(&mut host, &cfg, &arranque);
        arrancar_latido(&host, &cfg);
        serve::run_serve(host, &cfg);
        return;
    }

    arrancar_latido(&host, &cfg);
    repl(&mut host, &cfg, &arranque);
}

// ── Pico de memoria del propio proceso ────────────────────────────────

#[cfg(target_os = "linux")]
fn peak_rss_mb() -> Option<f64> {
    let status = std::fs::read_to_string("/proc/self/status").ok()?;
    for line in status.lines() {
        if let Some(rest) = line.strip_prefix("VmHWM:") {
            let kb: f64 = rest.trim().trim_end_matches("kB").trim().parse().ok()?;
            return Some(kb / 1024.0);
        }
    }
    None
}

#[cfg(windows)]
fn peak_rss_mb() -> Option<f64> {
    #[repr(C)]
    struct ProcessMemoryCounters {
        cb: u32,
        page_fault_count: u32,
        peak_working_set_size: usize,
        working_set_size: usize,
        quota_peak_paged_pool_usage: usize,
        quota_paged_pool_usage: usize,
        quota_peak_non_paged_pool_usage: usize,
        quota_non_paged_pool_usage: usize,
        pagefile_usage: usize,
        peak_pagefile_usage: usize,
    }

    #[link(name = "kernel32")]
    extern "system" {
        fn GetCurrentProcess() -> *mut std::ffi::c_void;
        fn K32GetProcessMemoryInfo(
            handle: *mut std::ffi::c_void,
            counters: *mut ProcessMemoryCounters,
            cb: u32,
        ) -> i32;
    }

    unsafe {
        let mut c: ProcessMemoryCounters = std::mem::zeroed();
        c.cb = std::mem::size_of::<ProcessMemoryCounters>() as u32;
        let ok = K32GetProcessMemoryInfo(GetCurrentProcess(), &mut c, c.cb);
        if ok != 0 {
            Some(c.peak_working_set_size as f64 / 1e6)
        } else {
            None
        }
    }
}

#[cfg(not(any(target_os = "linux", windows)))]
fn peak_rss_mb() -> Option<f64> {
    None
}
