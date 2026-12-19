use chrono::{Local, SecondsFormat};
use serde_json::{json, Map, Value};
use std::io::Write;
use std::path::PathBuf;
use std::{env, fs};

pub struct Registry {
    messages: Map<String, Value>,
}

fn sources() -> Vec<PathBuf> {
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
        _ => true,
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

    pub fn render(&self, topic: &str, data: &Value) -> Result<Rendered, String> {
        let Some((pattern, decl)) = self.find(topic) else {
            return Err(format!("{topic} is not declared in t3os.bus.messages"));
        };
        let kind = decl["kind"].as_str().unwrap_or("event");
        if kind != "event" {
            return Err(format!("{topic} is declared as a {kind} topic ({pattern}), not an event"));
        }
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
                Some(v) if !type_ok(ty, v) => return Err(format!("{topic}: data.{name} must be {ty}, got {v}")),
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

pub fn event(source: &str, r: &Rendered, data: Value) -> Value {
    let mut v = json!({
        "timestamp": Local::now().to_rfc3339_opts(SecondsFormat::Millis, false),
        "source": source,
        "level": r.level,
        "description": r.description,
        "data": data,
    });
    if let Some(d) = &r.detail {
        v["detail"] = json!(d);
    }
    if let Some(i) = &r.icon {
        v["icon"] = json!(i);
    }
    v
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
