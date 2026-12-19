{
  "cron/status" = {
    kind = "state";
    summary = "Whether the t3cron daemon is connected.";
    value = "online or offline (last will)";
  };
  "cron/jobs" = {
    kind = "state";
    summary = "All scheduled jobs.";
    value = "JSON array of {key, schedule, topic, payload, next}";
  };
  "cron/set" = {
    kind = "command";
    summary = "Add or replace a job.";
    value = "JSON {key, schedule, topic, payload}";
  };
  "cron/delete" = {
    kind = "command";
    value = "job key";
  };
  "cron/run" = {
    kind = "command";
    value = "job key";
  };
  "cron/error" = {
    summary = "t3cron could not do something.";
    level = "error";
    data = {
      key = "string?";
      reason = "string";
    };
    text = "{reason}";
    detail = "[job {key}]";
    icon = "󰥔";
  };
  "cron/fired" = {
    summary = "A job published its payload.";
    level = "verbose";
    data = {
      key = "string";
      topic = "string";
    };
    text = "Cron job {key} fired on {topic}.";
    icon = "󰥔";
  };
  "systemd/+/failed" = {
    summary = "A system or user unit entered the failed state.";
    level = "error";
    data = {
      unit = "string";
      scope = "string";
      log = "string";
    };
    text = "{unit} failed.";
    detail = "{log|last|cut:160}";
    icon = "󰒓";
  };
  "systemd/+/recovered" = {
    summary = "A failed unit is no longer failed.";
    data.unit = "string";
    text = "{unit} is no longer failed.";
    icon = "󰒓";
  };
  "notify/+" = {
    summary = "A desktop notification (notify-send and friends), cleaned into one sentence by the notify bridge.";
    level = {
      by = "critical";
      cases.true = "warn";
      default = "info";
    };
    data = {
      app = "string";
      sentence = "string";
      critical = "boolean";
    };
    text = "{sentence|squash|cut:200}";
    icon = {
      by = "topic.1";
      cases.blueman = "󰂯";
      default = "󰂚";
    };
  };
  "screen/shot" = {
    data = {
      path = "string";
      mode = "string";
      interactive = "boolean";
      copied = "boolean";
    };
    text = "Screenshot saved[ and copied to clipboard{copied?}].";
    detail = "{path|basename}";
    icon = "󰄀";
  };
  "screen/ocr" = {
    data = {
      text = "string";
      words = "integer";
    };
    text = "OCR read {words} {words|plural:word}.";
    detail = "{text|squash|cut:80}";
    icon = "󰈚";
  };
  "screen/color" = {
    data.color = "string";
    text = "Picked colour {color}.";
    icon = "󰈋";
  };
  "screen/record/state" = {
    kind = "state";
    summary = "The running recording or stream.";
    value = "idle, or JSON {output, x, y, w, h, path, mode, what, interactive, cam, audio, stream, title, started}";
  };
  "screen/record/started" = {
    data = {
      what = "string";
      path = "string";
      mode = "string";
      interactive = "boolean";
      cam = "boolean";
    };
    text = "Started recording {what}.";
    detail = "{path|basename}";
    icon = "󰻂";
  };
  "screen/record/stopped" = {
    data = {
      what = "string";
      path = "string";
      seconds = "integer";
      mode = "string";
    };
    text = "Recorded {what} for {seconds}s.";
    detail = "{path|basename}";
    icon = "󰻂";
  };
  "screen/record/failed" = {
    level = "error";
    data = {
      what = "string";
      log = "string";
    };
    text = "Recording {what} failed, wf-recorder produced no file.";
    detail = "{log|last|cut:160}";
    icon = "󰻂";
  };
  "screen/raw/started" = {
    data = {
      output = "string";
      path = "string";
    };
    text = "Started a raw recording of {output}.";
    detail = "{path|basename}";
    icon = "󰻂";
  };
  "screen/raw/stopped" = {
    data.path = "string";
    text = "Raw recording saved.";
    detail = "{path|basename}";
    icon = "󰻂";
  };
  "screen/stream/started" = {
    data = {
      title = "string";
      mode = "string";
      cam = "boolean";
    };
    text = "Went live on Twitch.";
    detail = "{title}";
    icon = "󰕃";
  };
  "screen/stream/stopped" = {
    data.seconds = "integer";
    text = "Twitch stream ended after {seconds}s.";
    icon = "󰕃";
  };
  "screen/stream/reconnecting" = {
    level = "warn";
    data = {
      backoff = "integer";
      log = "string";
    };
    text = "Twitch stream dropped, reconnecting in {backoff}s.";
    detail = "{log|last|cut:160}";
    icon = "󰕃";
  };
  "screen/stream/failed" = {
    level = "error";
    data.reason = "string";
    text = "{reason}";
    icon = "󰕃";
  };
}
