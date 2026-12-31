#include "nmcu_frame.h"
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
typedef struct {unsigned calls;int mode;uint8_t last_seq;uint32_t last_value;} fake;
static int exchange(void *ctx,const uint8_t req[16],uint8_t rsp[16]) {
 fake *f=ctx;f->calls++;f->last_seq=req[3];
 assert(req[0]==0xa5 && req[1]==1);
 assert(req[14]==(uint8_t)(nmcu_frame_crc16(req,14)>>8));
 assert(req[15]==(uint8_t)nmcu_frame_crc16(req,14));
 f->last_value=((uint32_t)req[6]<<24)|((uint32_t)req[7]<<16)|((uint32_t)req[8]<<8)|req[9];
 if(f->mode==1)return -1;
 memset(rsp,0,16);rsp[0]=0x5a;rsp[1]=1;rsp[3]=req[3];
 rsp[2]=(f->mode==2)?2:(f->mode==6?3:0);
 rsp[4]=0xde;rsp[5]=0xad;rsp[6]=0xbe;rsp[7]=0xef;
 if(f->mode==4)rsp[3]++;
 if(f->mode==5)rsp[8]=1;
 uint16_t crc=nmcu_frame_crc16(rsp,14);rsp[14]=(uint8_t)(crc>>8);rsp[15]=(uint8_t)crc;
 if(f->mode==3)rsp[15]^=1;
 return 0;
}
int main(void) {
 const uint8_t vector[]="123456789";
 assert(nmcu_frame_crc16(vector,9)==0x29b1);
 fake f={0};nmcu_frame_transport t={&f,exchange,254};uint32_t value=0;
 assert(nmcu_frame_write32(&t,0x1234,0x89abcdef)==0 && f.last_value==0x89abcdef && f.last_seq==254);
 assert(nmcu_frame_read32(&t,0x1234,&value)==0 && value==0xdeadbeef && f.last_seq==255);
 assert(nmcu_frame_read32(&t,0x1234,&value)==0 && f.last_seq==0);
 for(int mode=1;mode<=6;mode++) {
  f.mode=mode;unsigned before=f.calls;value=0x12345678;
  int rc=nmcu_frame_read32(&t,0,&value);
  assert(rc==(mode==2?1:-1));assert(value==0x12345678);assert(f.calls==before+1);
 }
 assert(nmcu_frame_read32(NULL,0,&value)==-1);
 assert(nmcu_frame_read32(&t,0,NULL)==-1);
 puts("PASS frame CRC, sequence, byte order, corruption and no retries");return 0;
}
