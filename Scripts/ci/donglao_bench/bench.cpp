// Đo LM + flow head (dtts_generate_latents): ms/khung, CPU-ms/khung, tổng kiểm latent; ghi latent ra file để so hai bản.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <fstream>
#include <string>
#include <vector>
#include "dtts_c.h"
int main(int argc, char** argv) {
    if (argc < 6) return 2;
    const char *model = argv[1], *voicef = argv[2], *lines = argv[3], *out = argv[4];
    const int rep = atoi(argv[5]);
    std::ifstream vf(voicef, std::ios::binary); std::vector<float> voice; { float x; while (vf.read((char*)&x, 4)) voice.push_back(x); }
    auto o = dtts_default_options(); o.lm_threads = 1; o.dec_threads = 1; o.kv_f16 = 1; o.poll = 0; o.use_mmap = 1;
    auto* e = dtts_create(model, &o); if (!e) { fprintf(stderr, "%s\n", dtts_last_error(nullptr)); return 1; }
    auto p = dtts_default_params(); p.seed = 42; p.max_sec = 20;
    std::vector<std::string> ph; { std::ifstream f(lines); std::string l; while (std::getline(f, l)) if (!l.empty()) ph.push_back(l.substr(0, l.find('\t'))); }
    std::ofstream of(out, std::ios::binary);
    std::vector<double> per, pre; 
    for (int r = 0; r <= rep; r++) {
        int frames = 0; double gen = 0, pf = 0; clock_t c0 = clock();
        for (auto& s : ph) {
            std::vector<int32_t> ids(s.size() + 16); int dropped = 0;
            int n = dtts_ids_from_phonemes(e, s.c_str(), ids.data(), (int)ids.size(), &dropped);
            float* lat = nullptr; int fr = 0; dtts_stats st{};
            if (dtts_generate_latents(e, ids.data(), n, voice.data(), (int)voice.size() / 64, &p, &lat, &fr, &st)) { fprintf(stderr, "%s\n", dtts_last_error(e)); return 1; }
            if (r == 0) { of.write((char*)&fr, 4); of.write((char*)lat, (size_t)fr * 256); printf("frames=%d dropped=%d\n", fr, dropped); }
            frames += fr; gen += st.generate_ms; pf += st.prefill_ms; dtts_free_latents(lat);
        }
        if (r) { per.push_back((gen - pf) / frames); pre.push_back(pf / frames); }
        if (r == rep) printf("cpu %.3f ms/frame\n", 1e3 * double(clock() - c0) / CLOCKS_PER_SEC / frames);
    }
    std::sort(per.begin(), per.end()); std::sort(pre.begin(), pre.end());
    if (rep) printf("median step %.3f ms/frame, prefill %.3f ms/frame, best step %.3f\n", per[per.size() / 2], pre[pre.size() / 2], per[0]);
    dtts_free(e);
}
