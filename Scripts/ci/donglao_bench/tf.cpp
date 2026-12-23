// Teacher forcing: model tham chiếu f16 sinh latent, model q8 nhận đúng latent + nhiễu đó; in sai số từng khung so tham chiếu.
#include <cmath>
#include <cstring>
#include <cstdio>
#include <fstream>
#include <random>
#include <string>
#include "dtts.h"
using namespace dtts;
int main(int c, char** a) { // tf ref.gguf|- q8.gguf voice lines refdump maxlines
    std::ifstream vf(a[3], std::ios::binary); std::vector<float> v; { float x; while (vf.read((char*)&x, 4)) v.push_back(x); } int nv = v.size() / 64;
    std::vector<std::string> L; { std::ifstream f(a[4]); std::string l; while (std::getline(f, l)) L.push_back(l.substr(0, l.find('\t'))); }
    bool make = std::string(a[1]) != "-"; Engine er(a[2]); // chỉ để lấy id
    Weights w(make ? a[1] : a[2]); LM lm(w, 1, 1024, KvType::F16, 0);
    std::fstream d(a[5], std::ios::binary | (make ? std::ios::out : std::ios::in)); double es = 0, ss = 0, em = 0; int nfr = 0;
    std::mt19937 g(7); std::normal_distribution<float> N(0, std::sqrt(0.7f));
    std::vector<float> bos(64); std::memcpy(bos.data(), w.get("bos_latent")->data, 256);
    for (size_t k = 0; k < L.size() && (int)k < atoi(a[6]); k++) { auto ids = er.ids_from_phonemes(L[k]); lm.reset(); std::vector<float> prev = bos, out(64), ref(64), no(64);
        for (int t = 0; t < 30; t++) { float e, er_; for (auto& x : no) x = N(g);
            if (!t) lm.prefill(ids.data(), ids.size(), v.data(), nv, prev.data(), no.data(), out.data(), &e); else lm.step(prev.data(), no.data(), out.data(), &e);
            if (make) { d.write((char*)out.data(), 256); d.write((char*)&e, 4); prev = out; }
            else { d.read((char*)ref.data(), 256); d.read((char*)&er_, 4); for (int i = 0; i < 64; i++) { es += std::pow(out[i] - ref[i], 2); ss += ref[i] * ref[i]; } em += std::fabs(e - er_); nfr++; prev = ref; } } }
    if (!make) printf("SNR vs f16 %.2f dB, |eos| err %.3f\n", 10 * std::log10(ss / es), em / nfr);
}
