// CPU-ms/khung: chỉ latent (LM) và cả dtts_stream (LM + decoder ggml), xen kẽ 3 vòng.
#include <cstdio>
#include <ctime>
#include <fstream>
#include <string>
#include <vector>
#include "dtts_c.h"
int main(int c, char** a) {
    std::ifstream vf(a[2], std::ios::binary); std::vector<float> v; { float x; while (vf.read((char*)&x, 4)) v.push_back(x); }
    auto o = dtts_default_options(); o.lm_threads = o.dec_threads = 1; o.kv_f16 = 1; o.poll = 0; o.use_mmap = 1;
    auto* e = dtts_create(a[1], &o); if (!e) return 1;
    auto p = dtts_default_params(); p.seed = 42; p.max_sec = 20; p.chunk_frames = 16; p.first_chunk = 1; p.overlap = 0;
    std::vector<std::string> ph; std::ifstream f(a[3]); std::string l; while (std::getline(f, l) && ph.size() < 6) if (!l.empty()) ph.push_back(l.substr(0, l.find('\t')));
    for (int r = 0; r < 4; r++) for (int m = 0; m < 2; m++) {
        int fr = 0; clock_t t = clock();
        for (auto& s : ph) { std::vector<int32_t> ids(s.size() + 16); int d; int n = dtts_ids_from_phonemes(e, s.c_str(), ids.data(), ids.size(), &d); dtts_stats st{};
            if (m) dtts_stream(e, ids.data(), n, v.data(), v.size() / 64, &p, [](const float*, size_t, void*) { return 0; }, nullptr, &st);
            else { float* L; int k; dtts_generate_latents(e, ids.data(), n, v.data(), v.size() / 64, &p, &L, &k, &st); dtts_free_latents(L); }
            fr += st.frames; }
        if (r) printf("%s cpu %.2f ms/khung (%d)\n", m ? "LM+decoder ggml" : "chi LM", 1e3 * double(clock() - t) / CLOCKS_PER_SEC / fr, fr);
    }
}
