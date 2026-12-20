use chrono::{Local, SecondsFormat};
use serde_json::{json, Map, Value};
use std::io::Write;
use std::path::PathBuf;
use std::{env, fs};

pub struct Registry {
    messages: Map<String, Value>,
}

fn sources() -> Vec<PathBuf> {
    if let Ok(p) = env::var("T3BUS_MESSAGES") {
        if !p.is_empty() {
            return vec![PathBuf::from(p)];
        }
    }
    let mut out = vec![PathBuf::from("/etc/t3bus/messages.json")];
    let config = env::var("XDG_CONFIG_HOME")
        .ok()
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .or_else(|| env::var("HOME").ok().map(|h| PathBuf::from(h).join(".config")));
    if let Some(c) = config {
        out.push(c.join("t3bus/messages.json"));
    }
    out
}

pub fn matches(pattern: &str, topic: &str) -> bool {
    let p: Vec<&str> = pattern.split('/').collect();
    let t: Vec<&str> = topic.split('/').collect();
    for (i, seg) in p.iter().enumerate() {
        if *seg == "#" {
            return true;
        }
        if i >= t.len() || (*seg != "+" && *seg != t[i]) {
            return false;
        }
    }
    p.len() == t.len()
}

fn type_ok(want: &str, v: &Value) -> bool {
    match want {
        "string" => v.is_string(),
        "integer" => v.is_i64() || v.is_u64(),
        "number" => v.is_number(),
        "boolean" => v.is_boolean(),
        "array" => v.is_array(),
        "object" => v.is_object(),
        w if w.contains('|') => v.as_str().is_some_and(|s| w.split('|').any(|o| o == s)),
        _ => true,
    }
}

pub fn show_type(ty: &str) -> String {
    if ty.contains('|') {
        ty.split('|').map(|o| format!("\"{o}\"")).collect::<Vec<_>>().join(" | ")
    } else {
        ty.to_string()
    }
}

fn truthy(v: &Value) -> bool {
    match v {
        Value::Null => false,
        Value::Bool(b) => *b,
        Value::String(s) => !s.is_empty(),
        Value::Array(a) => !a.is_empty(),
        Value::Number(n) => n.as_f64() != Some(0.0),
        Value::Object(o) => !o.is_empty(),
    }
}

fn plain(v: &Value) -> String {
    match v {
        Value::Null => String::new(),
        Value::String(s) => s.clone(),
        Value::Array(a) => a.iter().map(plain).collect::<Vec<_>>().join(", "),
        other => other.to_string(),
    }
}

fn lookup<'a>(ctx: &'a Value, path: &str) -> &'a Value {
    path.split('.').fold(ctx, |v, k| match v {
        Value::Array(a) => k.parse::<usize>().ok().and_then(|i| a.get(i)).unwrap_or(&Value::Null),
        _ => v.get(k).unwrap_or(&Value::Null),
    })
}

fn filter(value: String, raw: &Value, f: &str) -> String {
    let (name, arg) = f.split_once(':').unwrap_or((f, ""));
    match name {
        "basename" => value.rsplit('/').next().unwrap_or("").to_string(),
        "lower" => value.to_lowercase(),
        "upper" => value.to_uppercase(),
        "line" => value.lines().next().unwrap_or("").to_string(),
        "last" => value.lines().map(str::trim).filter(|l| !l.is_empty()).last().unwrap_or("").to_string(),
        "squash" => value.split_whitespace().collect::<Vec<_>>().join(" "),
        "count" => match raw {
            Value::Array(a) => a.len().to_string(),
            _ => value,
        },
        "cut" => {
            let n: usize = arg.parse().unwrap_or(80);
            if value.chars().count() > n {
                format!("{}…", value.chars().take(n.saturating_sub(1)).collect::<String>())
            } else {
                value
            }
        }
        "plural" => {
            let (one, many) = arg.split_once(',').unwrap_or((arg, ""));
            let n = raw.as_f64().unwrap_or(0.0);
            if n == 1.0 {
                one.to_string()
            } else if many.is_empty() {
                format!("{one}s")
            } else {
                many.to_string()
            }
        }
        "pick" => {
            let field = plain(raw);
            arg.split(',')
                .find_map(|pair| pair.split_once('=').filter(|(k, _)| *k == field).map(|(_, v)| v.to_string()))
                .unwrap_or(value)
        }
        _ => value,
    }
}

fn placeholder(ctx: &Value, expr: &str) -> (String, bool) {
    let test_only = expr.ends_with('?');
    let expr = expr.trim_end_matches('?');
    let mut parts = expr.split('|');
    let raw = lookup(ctx, parts.next().unwrap_or("").trim());
    let ok = truthy(raw);
    if test_only {
        return (String::new(), ok);
    }
    let mut out = plain(raw);
    for f in parts {
        out = filter(out, raw, f.trim());
    }
    (out, ok)
}

fn render_flat(ctx: &Value, tpl: &str) -> (String, bool) {
    let mut out = String::new();
    let mut all = true;
    let mut rest = tpl;
    while let Some(start) = rest.find('{') {
        out.push_str(&rest[..start]);
        let Some(end) = rest[start..].find('}') else {
            out.push_str(&rest[start..]);
            return (out, all);
        };
        let (s, ok) = placeholder(ctx, &rest[start + 1..start + end]);
        all &= ok;
        out.push_str(&s);
        rest = &rest[start + end + 1..];
    }
    out.push_str(rest);
    (out, all)
}

pub fn render(ctx: &Value, tpl: &str) -> String {
    let mut out = String::new();
    let mut rest = tpl;
    while let Some(start) = rest.find('[') {
        out.push_str(&render_flat(ctx, &rest[..start]).0);
        let Some(end) = rest[start..].find(']') else {
            rest = &rest[start..];
            break;
        };
        let (s, ok) = render_flat(ctx, &rest[start + 1..start + end]);
        if ok {
            out.push_str(&s);
        }
        rest = &rest[start + end + 1..];
    }
    out.push_str(&render_flat(ctx, rest).0);
    out
}

fn resolve(ctx: &Value, spec: &Value) -> Option<String> {
    match spec {
        Value::String(t) => Some(render(ctx, t)),
        Value::Object(o) => {
            let by = o.get("by").and_then(Value::as_str)?;
            let key = plain(lookup(ctx, by));
            let chosen = o
                .get("cases")
                .and_then(|c| c.get(&key))
                .filter(|v| !v.is_null())
                .or_else(|| o.get("default").filter(|v| !v.is_null()))?;
            resolve(ctx, chosen)
        }
        _ => None,
    }
}

pub struct Rendered {
    pub level: String,
    pub description: String,
    pub detail: Option<String>,
    pub icon: Option<String>,
}

impl Registry {
    pub fn load() -> Registry {
        let mut messages = Map::new();
        for p in sources() {
            if let Ok(text) = fs::read_to_string(&p) {
                match serde_json::from_str::<Value>(&text) {
                    Ok(Value::Object(m)) => messages.extend(m),
                    _ => eprintln!("{} is not a JSON object, ignoring it", p.display()),
                }
            }
        }
        Registry { messages }
    }

    pub fn find(&self, topic: &str) -> Option<(&str, &Value)> {
        self.messages
            .iter()
            .filter(|(p, _)| matches(p, topic))
            .max_by_key(|(p, _)| p.split('/').filter(|s| *s != "+" && *s != "#").count() * 100 + p.len())
            .map(|(p, v)| (p.as_str(), v))
    }

    pub fn retain(&self, topic: &str) -> bool {
        self.find(topic).is_some_and(|(_, d)| d["retain"].as_bool().unwrap_or(false))
    }

    pub fn render(&self, topic: &str, data: &Value) -> Result<Rendered, String> {
        let Some((pattern, decl)) = self.find(topic) else {
            return Err(format!("{topic} is not declared in t3os.bus.messages"));
        };
        let _ = pattern;
        let Some(fields) = data.as_object() else {
            return Err("--data must be a JSON object".into());
        };
        let schema = decl["data"].as_object().cloned().unwrap_or_default();
        for (name, want) in &schema {
            let want = want.as_str().unwrap_or("string");
            let optional = want.ends_with('?');
            let ty = want.trim_end_matches('?');
            match fields.get(name) {
                None | Some(Value::Null) if optional => {}
                None | Some(Value::Null) => return Err(format!("{topic}: data.{name} ({ty}) is missing")),
                Some(v) if !type_ok(ty, v) => return Err(format!("{topic}: data.{name} must be {}, got {v}", show_type(ty))),
                _ => {}
            }
        }
        if let Some(extra) = fields.keys().find(|k| !schema.contains_key(*k)) {
            return Err(format!("{topic}: data.{extra} is not declared (declared: {})", schema.keys().cloned().collect::<Vec<_>>().join(", ")));
        }
        let mut ctx = data.clone();
        let segs: Vec<Value> = topic.split('/').map(|s| json!(s)).collect();
        ctx["topic"] = Value::Array(segs);
        let level = resolve(&ctx, &decl["level"]).unwrap_or_else(|| "info".into());
        if !crate::LEVELS.contains(&level.as_str()) {
            return Err(format!("{topic}: declared level resolved to {level:?}"));
        }
        let description = resolve(&ctx, &decl["text"]).filter(|s| !s.trim().is_empty()).ok_or_else(|| format!("{topic}: text rendered empty"))?;
        let detail = resolve(&ctx, &decl["detail"]).filter(|s| !s.trim().is_empty());
        let icon = resolve(&ctx, &decl["icon"]).filter(|s| !s.is_empty());
        Ok(Rendered { level, description, detail, icon })
    }
}

pub fn event(source: &str, data: Value) -> Value {
    json!({
        "timestamp": Local::now().to_rfc3339_opts(SecondsFormat::Millis, false),
        "source": source,
        "data": data,
    })
}

pub fn stamp() -> Option<std::time::SystemTime> {
    sources().iter().filter_map(|p| fs::metadata(p).and_then(|m| m.modified()).ok()).max()
}

pub fn present(reg: &Registry, topic: &str, payload: &[u8]) -> Option<Value> {
    let origin = match reg.find(topic) {
        Some(_) => None,
        None => topic.split_once('/').and_then(|(h, inner)| reg.find(inner).map(|_| h.to_string())),
    };
    let inner = match &origin {
        Some(h) => &topic[h.len() + 1..],
        None => topic,
    };
    let v: Value = serde_json::from_slice(payload).ok()?;
    let o = v.as_object()?;
    if !o.get("timestamp").is_some_and(Value::is_string) || !o.get("source").is_some_and(Value::is_string) {
        return None;
    }
    let (timestamp, source, data) = (o["timestamp"].clone(), o["source"].clone(), o.get("data").cloned().unwrap_or_else(|| json!({})));
    let r = reg.render(inner, &data);
    let r = r.unwrap_or_else(|e| Rendered {
        level: "info".into(),
        description: topic.to_string(),
        detail: Some(format!("{e}: {data}")),
        icon: None,
    });
    let mut out = json!({
        "topic": topic,
        "timestamp": timestamp,
        "source": source,
        "level": r.level,
        "description": r.description,
        "data": data,
    });
    if let Some(h) = origin {
        out["origin"] = json!(h);
    }
    if let Some(d) = r.detail {
        out["detail"] = json!(d);
    }
    if let Some(i) = r.icon {
        out["icon"] = json!(i);
    }
    Some(out)
}

pub fn reject_log() -> PathBuf {
    env::var("XDG_STATE_HOME")
        .ok()
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .or_else(|| env::var("HOME").ok().map(|h| PathBuf::from(h).join(".local/state")))
        .unwrap_or_else(|| PathBuf::from("/tmp"))
        .join("t3bus/rejected.jsonl")
}

pub fn reject(topic: &str, source: &str, data: &Value, reason: &str) {
    let path = reject_log();
    if let Some(dir) = path.parent() {
        let _ = fs::create_dir_all(dir);
    }
    let line = json!({
        "timestamp": Local::now().to_rfc3339_opts(SecondsFormat::Millis, false),
        "topic": topic,
        "source": source,
        "reason": reason,
        "data": data,
    });
    if let Ok(mut f) = fs::OpenOptions::new().create(true).append(true).open(&path) {
        let _ = writeln!(f, "{line}");
    }
}

struct Pal {
    accent: String,
    muted: String,
    text: String,
    title: String,
    red: String,
    black: String,
    note: String,
    accent_bg: String,
    red_bg: String,
    yellow_bg: String,
    bold: &'static str,
    reset: &'static str,
}

fn bg(var: &str, fallback: &str) -> String {
    fg(var, fallback).replacen("[38;", "[48;", 1)
}

fn fg(var: &str, fallback: &str) -> String {
    let hex = env::var(var).unwrap_or_else(|_| fallback.to_string());
    let h = hex.trim_start_matches('#');
    let p = |i: usize| u8::from_str_radix(h.get(i..i + 2).unwrap_or("cc"), 16).unwrap_or(204);
    format!("\x1b[38;2;{};{};{}m", p(0), p(2), p(4))
}

impl Pal {
    fn new(color: bool) -> Pal {
        if !color {
            return Pal { accent: String::new(), muted: String::new(), text: String::new(), title: String::new(), red: String::new(), black: String::new(), note: String::new(), accent_bg: String::new(), red_bg: String::new(), yellow_bg: String::new(), bold: "", reset: "" };
        }
        Pal {
            accent: fg("T3OS_THEME_ACCENT", "#1d9eb6"),
            muted: fg("T3OS_THEME_BASE03", "#666666"),
            text: fg("T3OS_THEME_BASE05", "#cccccc"),
            title: fg("T3OS_THEME_BASE06", "#e0e0e0"),
            red: fg("T3OS_THEME_BASE08", "#e06c75"),
            black: fg("T3OS_THEME_BASE00", "#000000"),
            note: fg("T3OS_THEME_BASE0D", "#61afef"),
            accent_bg: bg("T3OS_THEME_ACCENT", "#1d9eb6"),
            red_bg: bg("T3OS_THEME_BASE08", "#e06c75"),
            yellow_bg: bg("T3OS_THEME_BASE0A", "#e5c07b"),
            bold: "\x1b[1m",
            reset: "\x1b[0m",
        }
    }

    fn level_bg(&self, l: &str) -> &str {
        match l {
            "error" => &self.red_bg,
            "warn" => &self.yellow_bg,
            _ => &self.accent_bg,
        }
    }
}

pub fn describe(reg: &Registry, topic: &str, color: bool) -> Result<String, String> {
    let Some((pattern, decl)) = reg.messages.get_key_value(topic).map(|(k, v)| (k.as_str(), v)).or_else(|| reg.find(topic)) else {
        return Err(format!("{topic} is not declared in t3os.bus.messages"));
    };
    let p = Pal::new(color);
    let r = p.reset;
    let mut out = Vec::new();
    if let Some(s) = decl["summary"].as_str().filter(|s| !s.is_empty()) {
        out.push(format!("{}{s}{r}", p.title));
        out.push(String::new());
    }
    out.push(format!("{}{}{pattern}{r}", p.note, p.bold));
    let fields = decl["data"].as_object().cloned().unwrap_or_default();
    if fields.is_empty() {
        out.push(format!("  {}no data{r}", p.muted));
    } else {
        for (k, v) in &fields {
            let t = v.as_str().unwrap_or("string");
            let q = if t.ends_with('?') { "?" } else { "" };
            let ty = t.trim_end_matches('?');
            let shown = if ty.contains('|') {
                ty.split('|').map(|o| format!("{}\"{o}\"{r}", p.text)).collect::<Vec<_>>().join(&format!(" {}|{r} ", p.muted))
            } else {
                format!("{}{ty}{r}", p.accent)
            };
            out.push(format!("  {}{k}{}{q}{r}{}:{r} {shown}", p.title, p.muted, p.muted));
        }
    }
    let mut examples: Vec<(String, Value, String)> = decl["examples"]
        .as_array()
        .map(|a| {
            a.iter()
                .map(|e| {
                    let t = e["topic"].as_str().map(String::from).unwrap_or_else(|| pattern.replace('+', "example").replace('#', "example"));
                    (t, e["data"].clone(), "cli".to_string())
                })
                .collect()
        })
        .unwrap_or_default();
    if examples.is_empty() {
        let data: Map<String, Value> = fields
            .iter()
            .filter(|(_, v)| !v.as_str().unwrap_or("").ends_with('?'))
            .map(|(k, v)| {
                let ex = match v.as_str().unwrap_or("string") {
                    e if e.contains('|') => json!(e.split('|').next().unwrap_or("")),
                    "integer" => json!(3),
                    "number" => json!(1.5),
                    "boolean" => json!(true),
                    "array" => json!([]),
                    "object" => json!({}),
                    _ => json!(k),
                };
                (k.clone(), ex)
            })
            .collect();
        examples.push((pattern.replace('+', "example").replace('#', "example"), Value::Object(data), "cli".to_string()));
    }
    let time = Local::now().format("%H:%M:%S").to_string();
    let area = pattern.split('/').next().unwrap_or(pattern).to_uppercase();
    let w = area.chars().count().max(8);
    for (t, data, src) in &examples {
        let empty = json!({});
        let data = if data.is_null() { &empty } else { data };
        out.push(String::new());
        match reg.render(t, data) {
            Ok(x) => {
                let icon = x.icon.clone().filter(|i| !i.is_empty()).unwrap_or_else(|| "\u{f009a}".into());
                let bg = p.level_bg(&x.level);
                let blank = format!("{bg}   {r}");
                let mid = format!("{bg}{} {icon} {r}", p.black);
                out.push(format!("  {}{}{:>w$}{r}  {blank}  {}{}{}{r}", p.title, p.bold, area, p.title, p.bold, x.description));
                out.push(format!("  {}{:>w$}{r}  {mid}  {}{}{r}", p.muted, time, p.muted, x.detail.clone().unwrap_or_default()));
                out.push(format!("  {}{:>w$}{r}  {blank}", p.muted, src));
            }
            Err(e) => out.push(format!("  {}{:>w$}{r}  {}refused: {e}{r}", p.title, area, p.red)),
        }
    }
    Ok(out.join("\n"))
}
