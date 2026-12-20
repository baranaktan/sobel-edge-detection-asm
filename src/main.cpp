#include "image.h"
#include <iostream>
#include <string>
#include <vector>

extern "C" void __cdecl sobel_asm(int n, const short* input, short* output);
void sobel_c(int n, const short* input, short* output) {
    // 3x3 Sobel maskeleri ters cevrilmeden uygulanir
    static const int MX[3][3] = { { -1, 0, 1 },
                                  { -2, 0, 2 },
                                  { -1, 0, 1 } };
    static const int MY[3][3] = { { -1, -2, -1 },
                                  {  0,  0,  0 },
                                  {  1,  2,  1 } };

    for (int row = 0; row < n; ++row) {
        for (int col = 0; col < n; ++col) {
            const int idx = row * n + col;          // satir oncelikli indeks

            // Sinir pikselleri: 3x3 komsuluk tamamlanamaz, aynen kopyalanir
            if (row == 0 || row == n - 1 || col == 0 || col == n - 1) {
                output[idx] = input[idx];
                continue;
            }

            // Ic piksel: 3x3 komsulukta agirlikli toplamlar
            int gx = 0, gy = 0;
            for (int i = -1; i <= 1; ++i) {         // satir ofseti
                for (int j = -1; j <= 1; ++j) {     // sutun ofseti
                    const int p = input[(row + i) * n + (col + j)];
                    gx += MX[i + 1][j + 1] * p;
                    gy += MY[i + 1][j + 1] * p;
                }
            }

            // |Gx| + |Gy|, 255 ile sinirlandirilir
            if (gx < 0) gx = -gx;
            if (gy < 0) gy = -gy;
            int mag = gx + gy;
            if (mag > 255) mag = 255;

            output[idx] = static_cast<short>(mag);
        }
    }
}

static bool same(const std::vector<short>& a, const std::vector<short>& b) {
    return a == b;
}
int main(int argc, char* argv[]) {
    const std::string path = argc > 1 ? argv[1] : "image.pgm";
    int n=0; std::vector<short> input; std::string error;
    if (!load_pgm(path,n,input,error)) { std::cerr << error << '\n'; return 1; }
    // Sentinel values expose incomplete or unwritten output pixels.
    std::vector<short> cpp(input.size(), -1), assembly(input.size(), -1);
    sobel_c(n,input.data(),cpp.data());
    sobel_asm(n,input.data(),assembly.data());
    for (size_t i=0;i<cpp.size();++i) {
        if (cpp[i]<0 || cpp[i]>255 || assembly[i]<0 || assembly[i]>255) {
            std::cerr << "Incomplete or invalid output at index " << i << '\n'; return 2;
        }
    }
    if (!save_png("sobel_cpp.png",n,cpp,error) ||
        !save_png("sobel_asm.png",n,assembly,error)) {
        std::cerr << error << '\n'; return 3;
    }
    if (!same(cpp,assembly)) {
        for (size_t i=0;i<cpp.size();++i) if (cpp[i]!=assembly[i]) {
            std::cerr << "Mismatch at (" << i/n << ',' << i%n << "): C++=" << cpp[i]
                      << " ASM=" << assembly[i] << '\n'; break;
        }
        return 4;
    }
    std::cout << "Results match (" << n << " x " << n << ").\n"
              << "Files: sobel_cpp.png, sobel_asm.png\n";
    return 0;
}
