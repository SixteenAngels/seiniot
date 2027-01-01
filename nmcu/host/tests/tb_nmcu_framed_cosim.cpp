#include "Vnmcu_stream_top.h"
#include "verilated.h"
#include "nmcu_host.h"
#include "nmcu_frame.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>

struct simulation {
 Vnmcu_stream_top dut;
 bool corrupt_request=false,corrupt_response=false,stall_response=false;
 unsigned exchanges=0;
};
static void tick(simulation &s) {s.dut.clk=0;s.dut.eval();s.dut.clk=1;s.dut.eval();}
static bool send_byte(simulation &s,uint8_t data) {
 auto &d=s.dut;d.rx_valid=1;d.rx_data=data;
 for(unsigned i=0;i<20000;i++) {
  d.clk=0;d.eval();bool ready=d.rx_ready;
  d.clk=1;d.eval();
  if(ready){d.clk=0;d.rx_valid=0;d.eval();return true;}
 }
 d.clk=0;d.rx_valid=0;d.eval();return false;
}
extern "C" int simulated_exchange(void *ctx,const uint8_t request[16],uint8_t response[16]) {
 auto &s=*static_cast<simulation *>(ctx);auto &d=s.dut;s.exchanges++;d.tx_ready=0;
 for(unsigned i=0;i<16;i++) {
  uint8_t byte=request[i];
  if(i==15 && s.corrupt_request)byte^=1;
  if(!send_byte(s,byte))return -1;
 }
 s.corrupt_request=false;
 unsigned timeout=0;
 while(!d.tx_valid && timeout++<20000)tick(s);
 if(!d.tx_valid)return -1;
 if(s.stall_response) {
  uint8_t stable=d.tx_data;
  for(unsigned i=0;i<8;i++) {
   d.clk=0;d.tx_ready=0;d.eval();
   if(!d.tx_valid || d.tx_data!=stable || d.rx_ready)return -1;
   d.clk=1;d.eval();
  }
  s.stall_response=false;
 }
 for(unsigned i=0;i<16;i++) {
  bool got=false;
  for(unsigned j=0;j<20000;j++) {
   d.clk=0;d.tx_ready=1;d.eval();bool valid=d.tx_valid;uint8_t byte=d.tx_data;
   d.clk=1;d.eval();
   if(valid){response[i]=byte;got=true;break;}
  }
  if(!got)return -1;
 }
 d.clk=0;d.tx_ready=0;d.eval();
 if(s.corrupt_response){response[15]^=1;s.corrupt_response=false;}
 return 0;
}
static void require(bool ok,const char *why) {if(!ok){std::fprintf(stderr,"FAIL: %s\n",why);std::exit(1);}}
int main(int argc,char **argv) {
 Verilated::commandArgs(argc,argv);simulation s;auto &d=s.dut;
 d.rst=1;d.rx_valid=0;d.tx_ready=0;for(int i=0;i<4;i++)tick(s);d.rst=0;tick(s);
 nmcu_frame_transport framing{};framing.context=&s;framing.exchange=simulated_exchange;
 nmcu_bus bus{};bus.context=&framing;bus.read32=nmcu_frame_read32;bus.write32=nmcu_frame_write32;
 nmcu_host h{};uint32_t value=0,status=0;
 require(nmcu_host_init(&h,bus,64)==NMCU_OK,"host init");
 s.stall_response=true;require(nmcu_probe(&h)==NMCU_OK,"identity and stalled response");
 const int32_t input[4]={1,-2,3,4};
 for(unsigned i=0;i<4;i++)require(nmcu_scratch_write(&h,i,static_cast<uint32_t>(input[i]))==NMCU_OK,"load input");
 require(nmcu_scratch_write(&h,8,2)==NMCU_OK && nmcu_scratch_write(&h,9,static_cast<uint32_t>(-1))==NMCU_OK,"load weights");
 require(nmcu_start_copy(&h,0,16,4)==NMCU_OK && nmcu_wait(&h,NMCU_DMA,500,&status)==NMCU_OK,"DMA");
 require(nmcu_clear(&h,false,true)==NMCU_OK,"clear DMA");
 nmcu_conv_job job{};job.input_base=16;job.weight_base=8;job.output_base=32;job.samples=4;job.taps=2;
 job.multiplier=-3;job.shift=1;job.output_zero_point=-2;job.relu=false;
 require(nmcu_start_convolution(&h,&job)==NMCU_OK && nmcu_wait(&h,NMCU_CONV,500,&status)==NMCU_OK,"convolution");
 const uint32_t expected[3]={0xfffffff8u,8,0xfffffffbu};
 for(unsigned i=0;i<3;i++)require(nmcu_scratch_read(&h,32+i,&value)==NMCU_OK && value==expected[i],"scaled output");
 require(nmcu_clear(&h,true,false)==NMCU_OK,"clear convolution");
 require(nmcu_scratch_write(&h,50,0x12345678)==NMCU_OK,"initialize fault target");
 // CRC-valid but semantically invalid requests must be rejected before MMIO.
 for(unsigned variant=0;variant<4;variant++) {
  uint8_t req[16]={0},rsp[16]={0};req[0]=0xa5;req[1]=1;req[2]=2;req[3]=0x91;req[4]=0x10;req[5]=0xc8;req[9]=7;
  if(variant==0)req[1]=2;          // unsupported version
  if(variant==1)req[2]=0x7f;       // unsupported opcode
  if(variant==2)req[10]=1;         // nonzero reserved byte
  if(variant==3)req[2]=1;          // read with nonzero write data
  uint16_t crc=nmcu_frame_crc16(req,14);req[14]=static_cast<uint8_t>(crc>>8);req[15]=static_cast<uint8_t>(crc);
  require(simulated_exchange(&s,req,rsp)==0 && rsp[0]==0x5a && rsp[2]==1 && rsp[3]==0x91,"reject malformed frame");
  require(nmcu_frame_crc16(rsp,14)==((static_cast<uint16_t>(rsp[14])<<8)|rsp[15]),"malformed response CRC");
 }
 require(nmcu_scratch_read(&h,50,&value)==NMCU_OK && value==0x12345678,"malformed frame made no write");
 unsigned before=s.exchanges;s.corrupt_request=true;
 require(nmcu_scratch_write(&h,50,0xabcdef00)==NMCU_EDEVICE && s.exchanges==before+1,"reject corrupted request without retry");
 require(nmcu_scratch_read(&h,50,&value)==NMCU_OK && value==0x12345678,"corrupt request made no write");
 before=s.exchanges;s.corrupt_response=true;
 require(nmcu_scratch_write(&h,50,0xdeadbeef)==NMCU_EIO && s.exchanges==before+1,"reject corrupted response without retry");
 require(nmcu_scratch_read(&h,50,&value)==NMCU_OK && value==0xdeadbeef,"ambiguous response preserved actual write");
 // A truncated request is discarded after the configured inter-byte timeout.
 require(send_byte(s,0xa5) && send_byte(s,1) && send_byte(s,2),"partial request");
 for(unsigned i=0;i<40;i++)tick(s);
 require(nmcu_probe(&h)==NMCU_OK,"recovery from truncated frame");
 d.final();std::puts("PASS framed C host to RTL: CRC faults, timeout, DMA and convolution");return 0;
}
