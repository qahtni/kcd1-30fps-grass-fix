/* Native test of the new grass code: runs cave.S (the final jump is a ret here) and compares it with sig.h, which the plugin ships.
 *   gcc -O1 -DTEST -o test_cave test_cave.c cave.S -lm && ./test_cave        (x86-64 Linux; test_all.sh does it) */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
#include "sig.h"
extern const unsigned char cave_start[], cave_end[];
struct regs { void *rbp; float *spines; float *vel; float *pos; uint64_t rcx; uint64_t rdx; float xmm6_in; float xmm6_out; };
void run_cave(struct regs *r);
#define STEP 0.035f
static float frame[0x400/4];                 /* fake stack frame, [rbp+0x230] = root index*3 */
static float spines[64*6], vel[64*3], pos[64*3];
static double truth_lin(double t){ return 3.0 + 0.8*t; }
static double truth_sin(double t){ return 0.3*sin(t*2.1) + 0.05*sin(t*7.3); }
/* one rendered value per frame using the real cave; sim = sample of truth() every 35 ms, like the game holds poses */
static double run_model(double (*truth)(double), double fps, int frames, int patched, double *max_err, double *max_jump_ratio){
    double T = 0, S = truth(0), Sprev = S, v = 0, leftover = 0, tnow = 0, prev = S, mx = 0, sumabs = 0, maxabs = 0; int n = 0;
    for (int f = 0; f < frames; f++){
        double dt = 1.0/fps; tnow += dt; double dtcur = leftover + dt;
        while (dtcur > STEP){ T += STEP; Sprev = S; S = truth(T); v = (S - Sprev)/STEP; dtcur -= STEP; }
        leftover = dtcur;
        int root = 5, i = 7;                     /* arbitrary spine root / point indices */
        memset(spines, 0, sizeof spines); spines[root*6+4] = (float)(leftover*1000.0);   /* root speed.y = left-over ms */
        vel[i*3] = (float)v; vel[i*3+1] = 0; vel[i*3+2] = 0; pos[i*3] = (float)S; pos[i*3+1] = 1; pos[i*3+2] = 2;
        uint64_t idx = (uint64_t)root*3; memcpy((char*)frame + 0x230, &idx, 8);
        struct regs r = { frame, spines, vel, pos, (uint64_t)i*3, 0x1000, 1.0f, 0 };
        double rendered = S;
        if (patched){ run_cave(&r); rendered = pos[i*3]; }
        if (f > 20){ double e = fabs(rendered - truth(tnow - STEP)); if (e > mx) mx = e;
                     double d = fabs(rendered - prev); sumabs += d; if (d > maxabs) maxabs = d; n++; }
        prev = rendered;
    }
    *max_err = mx; *max_jump_ratio = maxabs / (sumabs / n);
    return 0;
}
int main(void){
    int bad = 0;
    /* 0. the shipped bytes are the ones tested here (all but the 5 of the final jump) */
    if (cave_end - cave_start != CAVE_LEN || memcmp(cave_start, CAVE, CAVE_TAIL_OFF) || memcmp(cave_start + CAVE_TAIL_OFF + 5, CAVE + CAVE_TAIL_OFF + 5, CAVE_LEN - CAVE_TAIL_OFF - 5)) bad++;
    printf("cave.S and sig.h: %s\n", bad ? "DIFFERENT" : "same bytes");
    /* 1. bit-exact check of the arithmetic and of the replaced instructions */
    srand(1234);
    for (int k = 0; k < 200000; k++){
        int root = rand()%60, i = rand()%64;
        for (int j = 0; j < 64*6; j++) spines[j] = (float)rand()/RAND_MAX*50.f - 25.f;
        for (int j = 0; j < 64*3; j++){ vel[j] = (float)rand()/RAND_MAX*8.f - 4.f; pos[j] = (float)rand()/RAND_MAX*4000.f; }
        float lo = (float)rand()/RAND_MAX*35.f; spines[root*6+4] = lo;
        float sp[64*6], ve[64*3], po[64*3]; memcpy(sp, spines, sizeof sp); memcpy(ve, vel, sizeof ve); memcpy(po, pos, sizeof po);
        uint64_t idx = (uint64_t)root*3; memcpy((char*)frame + 0x230, &idx, 8);
        float x6 = (float)rand()/RAND_MAX*2.f - 1.f;
        struct regs r = { frame, spines, vel, pos, (uint64_t)i*3, 0x7000 + k, x6, 0 };
        run_cave(&r);
        volatile float s = (35.0f - lo); s = s * -0.001f;
        for (int c = 0; c < 3; c++){ volatile float m = ve[i*3+c]*s; volatile float e = m + po[i*3+c]; if (memcmp((void*)&e, &pos[i*3+c], 4)) bad++; po[i*3+c] = e; }
        volatile float e6 = x6 * po[i*3];
        if (memcmp((void*)&e6, &r.xmm6_out, 4)) bad++;
        if (r.rdx != 0x7000u + k + 0x18) bad++;
        if (memcmp(po, pos, sizeof po) || memcmp(sp, spines, sizeof sp) || memcmp(ve, vel, sizeof ve)) bad++;   /* nothing else touched */
    }
    printf("arithmetic/side-effect check: %s (%d mismatches in 200000 runs)\n", bad ? "FAIL" : "PASS", bad);
    /* 2. motion model: stock (hold last pose) vs patched (cave), several frame rates */
    double fpss[] = { 30, 45, 60, 72, 90, 120, 144, 165, 240 };
    printf("%6s | %-34s | %-34s\n", "fps", "stock: err vs truth / jump ratio", "patched: err vs truth / jump ratio");
    for (unsigned q = 0; q < sizeof fpss/sizeof *fpss; q++){
        double e0, j0, e1, j1, e2, j2, e3, j3;
        run_model(truth_lin, fpss[q], 4000, 0, &e0, &j0); run_model(truth_lin, fpss[q], 4000, 1, &e1, &j1);
        run_model(truth_sin, fpss[q], 4000, 0, &e2, &j2); run_model(truth_sin, fpss[q], 4000, 1, &e3, &j3);
        printf("%6.0f | lin %.5f/%5.2f  sin %.5f/%5.2f | lin %.5f/%5.2f  sin %.5f/%5.2f\n", fpss[q], e0, j0, e2, j2, e1, j1, e3, j3);
        if (e1 > 1e-4 || j1 > 1.05) bad++;      /* linear motion must be reproduced exactly, one equal move per frame */
    }
    printf("model check: %s\n", bad ? "FAIL" : "PASS");
    return bad != 0;
}
