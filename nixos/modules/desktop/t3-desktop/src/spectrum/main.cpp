#include <balaclava/balaclava.h>

#include <chrono>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <string>

static balaclava::Balaclava *g_bala = nullptr;

static void on_signal(int) {
  if (g_bala)
    g_bala->stop();
}

int main(int argc, char *argv[]) {
  balaclava::Options opts;
  opts.target = argc > 1 ? argv[1] : "@DEFAULT_SINK@";
  opts.bars = argc > 2 ? std::atoi(argv[2]) : 32;
  const int fps = argc > 3 ? std::atoi(argv[3]) : 30;

  balaclava::Balaclava bala(opts);
  g_bala = &bala;
  std::signal(SIGINT, on_signal);
  std::signal(SIGTERM, on_signal);
  std::signal(SIGPIPE, on_signal);
  bala.start();

  const auto frame = std::chrono::microseconds(1000000 / (fps > 0 ? fps : 30));
  auto next = std::chrono::steady_clock::now();
  balaclava::Baclava out;
  std::string line;
  while (bala.poll(out)) {
    const auto now = std::chrono::steady_clock::now();
    if (now < next)
      continue;
    next = now + frame;
    line.clear();
    char num[16];
    std::snprintf(num, sizeof num, "%.3f", out.beat);
    line += num;
    for (float v : out.bars) {
      std::snprintf(num, sizeof num, " %.3f", v);
      line += num;
    }
    line += '\n';
    if (std::fputs(line.c_str(), stdout) < 0 || std::fflush(stdout) != 0)
      break;
  }
  bala.stop();
  return 0;
}
