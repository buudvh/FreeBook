# thêm bộ đếm giờ theo op (chỉ để đo)
import sys
p=sys.argv[1]+'/cpp/third_party/ggml/src/ggml-cpu/ggml-cpu.c'
s=open(p).read()
if 'OPPROF' not in s:
    s=s.replace('            ggml_compute_forward(&params, node);\n        }\n','''            int64_t t0 = ggml_time_ns_prof(); ggml_compute_forward(&params, node); opprof_add(node, ggml_time_ns_prof() - t0);
        }
''',1)
    k='static thread_ret_t ggml_graph_compute_thread(void * data) {'
    assert k in s
    s=s.replace(k,'''// OPPROF
#include <time.h>
static int64_t ggml_time_ns_prof(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1000000000LL+t.tv_nsec;}
static double opprof_t[512]; static long opprof_n[512];
static void opprof_dump(void){double tot=0;for(int i=0;i<512;i++)tot+=opprof_t[i];for(int i=0;i<512;i++)if(opprof_t[i]>tot*0.004)fprintf(stderr,"%-14s %-6s %6.2f%% %8.0f ns/op n=%ld\\n",i>=256?ggml_unary_op_name((enum ggml_unary_op)(i-256)):ggml_op_name((enum ggml_op)(i/2)),i<256&&i%2?"batch":"",100*opprof_t[i]/tot,opprof_t[i]/opprof_n[i],opprof_n[i]);fprintf(stderr,"total %.1f ms\\n",tot/1e6);}
static void opprof_add(struct ggml_tensor*n,int64_t d){static int r=0;if(!r){r=1;atexit(opprof_dump);}int i=n->op==GGML_OP_UNARY?256+(int)ggml_get_unary_op(n):(int)n->op*2+(n->ne[1]>1&&n->op==GGML_OP_MUL_MAT);opprof_t[i]+=d;opprof_n[i]++;}
'''+k,1)
    open(p,'w').write(s)
