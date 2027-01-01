#include "Vnmcu_mmio.h"
#include "verilated.h"
#include "nmcu_host.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>

struct simulation { Vnmcu_mmio dut; };
static void tick(simulation &s) {
 s.dut.clk=0;s.dut.eval();s.dut.clk=1;s.dut.eval();
}
static int transact(simulation &s,bool write,uint16_t address,uint32_t *value) {
 auto &d=s.dut;
 d.clk=0;d.req_valid=1;d.req_write=write;d.req_addr=address;
 d.req_wdata=write?*value:0;d.rsp_ready=0;d.eval();
 bool accepted=false;
 for(unsigned i=0;i<10000;i++) {
  d.clk=0;d.eval();bool ready=d.req_ready;
  d.clk=1;d.eval();
  if(ready){accepted=true;break;}
 }
 d.clk=0;d.req_valid=0;d.eval();
 if(!accepted)return -1;
 for(unsigned i=0;i<10000;i++) {
  d.clk=0;d.eval();
  if(d.rsp_valid) {
   uint32_t out=d.rsp_rdata;bool error=d.rsp_error;
   d.rsp_ready=1;d.eval();d.clk=1;d.eval();
   d.clk=0;d.rsp_ready=0;d.eval();
   if(!write)*value=out;
   return error?1:0;
  }
  d.clk=1;d.eval();
 }
 return -1;
}
extern "C" int sim_read(void *ctx,uint16_t addr,uint32_t *value) {
 return transact(*static_cast<simulation *>(ctx),false,addr,value);
}
extern "C" int sim_write(void *ctx,uint16_t addr,uint32_t value) {
 return transact(*static_cast<simulation *>(ctx),true,addr,&value);
}
static void require(bool condition,const char *what) {
 if(!condition){std::fprintf(stderr,"FAIL: %s\n",what);std::exit(1);}
}
int main(int argc,char **argv) {
 Verilated::commandArgs(argc,argv);
 simulation s;auto &d=s.dut;
 d.rst=1;d.req_valid=0;d.rsp_ready=0;
 for(int i=0;i<4;i++)tick(s);
 d.rst=0;tick(s);
 nmcu_bus bus{};bus.context=&s;bus.read32=sim_read;bus.write32=sim_write;
 nmcu_host h{};uint32_t status=0,value=0;
 require(nmcu_host_init(&h,bus,64)==NMCU_OK,"host init");
 require(nmcu_probe(&h)==NMCU_OK,"identity through RTL");
 const int32_t inputs[4]={1,-2,3,4};
 for(unsigned i=0;i<4;i++)require(nmcu_scratch_write(&h,i,static_cast<uint32_t>(inputs[i]))==NMCU_OK,"load input");
 require(nmcu_scratch_write(&h,8,2)==NMCU_OK,"load weight 0");
 require(nmcu_scratch_write(&h,9,static_cast<uint32_t>(-1))==NMCU_OK,"load weight 1");
 require(nmcu_start_copy(&h,0,16,4)==NMCU_OK,"start DMA");
 require(nmcu_wait(&h,NMCU_DMA,500,&status)==NMCU_OK,"DMA completion");
 require(nmcu_clear(&h,false,true)==NMCU_OK,"clear DMA status");
 nmcu_conv_job job{};job.input_base=16;job.weight_base=8;job.output_base=32;
 job.samples=4;job.taps=2;job.multiplier=1;job.shift=0;job.output_zero_point=0;job.relu=false;
 require(nmcu_start_convolution(&h,&job)==NMCU_OK,"start convolution");
 require(nmcu_start_copy(&h,0,20,2)==NMCU_EBUSY,"reject concurrent start");
 require(nmcu_wait(&h,NMCU_CONV,500,&status)==NMCU_OK,"convolution completion");
 const uint32_t expected[3]={4,0xfffffff9u,2};
 for(unsigned i=0;i<3;i++){
  require(nmcu_scratch_read(&h,32+i,&value)==NMCU_OK,"read output");
  require(value==expected[i],"output mismatch");
 }
 require(nmcu_clear(&h,true,false)==NMCU_OK,"clear convolution status");
 // Exercise signed multiplier, nonzero shift and zero point through C packing and RTL.
 job.multiplier=-3;job.shift=1;job.output_zero_point=-2;job.relu=false;
 require(nmcu_start_convolution(&h,&job)==NMCU_OK,"start signed quantization");
 require(nmcu_wait(&h,NMCU_CONV,500,&status)==NMCU_OK,"signed quantization completion");
 const uint32_t scaled[3]={0xfffffff8u,8,0xfffffffbu};
 for(unsigned i=0;i<3;i++){
  require(nmcu_scratch_read(&h,32+i,&value)==NMCU_OK && value==scaled[i],"signed quantization result");
 }
 require(nmcu_clear(&h,true,false)==NMCU_OK,"clear signed quantization status");
 job.relu=true;
 require(nmcu_start_convolution(&h,&job)==NMCU_OK,"start ReLU quantization");
 require(nmcu_wait(&h,NMCU_CONV,500,&status)==NMCU_OK,"ReLU completion");
 const uint32_t activated[3]={0xfffffffeu,8,0xfffffffeu};
 for(unsigned i=0;i<3;i++){
  require(nmcu_scratch_read(&h,32+i,&value)==NMCU_OK && value==activated[i],"ReLU result");
 }
 require(nmcu_clear(&h,true,false)==NMCU_OK,"clear ReLU status");
 require(nmcu_scratch_read(&h,64,&value)==NMCU_EINVAL,"client rejects invalid memory");
 require(sim_read(&s,0x1001,&value)==1,"RTL rejects unaligned access");
 require(sim_write(&s,0x0008,3)==1,"RTL rejects simultaneous starts");
 require(sim_write(&s,0x002c,63)==0 && sim_write(&s,0x0030,50)==0 &&
         sim_write(&s,0x0034,2)==0 && sim_write(&s,0x0008,2)==0,"submit invalid DMA");
 require(nmcu_wait(&h,NMCU_DMA,500,&status)==NMCU_EDEVICE &&
         (status & NMCU_DMA_ERROR),"report hardware DMA descriptor error");
 d.final();std::puts("PASS C host to RTL: DMA, convolution, status and errors");
 return 0;
}
