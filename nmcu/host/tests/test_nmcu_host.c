#include "nmcu_host.h"
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

typedef struct {
 uint32_t reg[16],mem[64],identity,status;
 uint16_t fail_address;
 int fail_code;bool fail_after,stuck,fail_operation;
 unsigned calls,starts,polls,remaining,yields;
} fake_device;
static int check_fail(fake_device *d,uint16_t a,bool after) {
 return d->fail_code && d->fail_address==a && d->fail_after==after;
}
static int fake_read(void *ctx,uint16_t a,uint32_t *v) {
 fake_device *d=ctx;d->calls++;
 if(check_fail(d,a,false))return d->fail_code;
 if(a==0)*v=d->identity;
 else if(a==4) {
  d->polls++;
  if(d->remaining && !d->stuck) {
   d->remaining--;
   if(!d->remaining) {
    if(d->status&NMCU_DMA_BUSY)d->status=NMCU_DMA_DONE|(d->fail_operation?NMCU_DMA_ERROR:0);
    else if(d->status&NMCU_CONV_BUSY)d->status=NMCU_CONV_DONE|(d->fail_operation?NMCU_CONV_ERROR:0);
   }
  }
  *v=d->status;
 } else if(a>=0x1000 && a<0x1100) *v=d->mem[(a-0x1000)/4];
 else if(a>=0x10 && a<=0x34) *v=d->reg[a/4];
 else return 1;
 return check_fail(d,a,true)?d->fail_code:0;
}
static int fake_write(void *ctx,uint16_t a,uint32_t v) {
 fake_device *d=ctx;d->calls++;
 if(check_fail(d,a,false))return d->fail_code;
 if(a==8) {
  if(v&4)d->status&=~(NMCU_CONV_DONE|NMCU_CONV_ERROR);
  if(v&8)d->status&=~(NMCU_DMA_DONE|NMCU_DMA_ERROR);
  if(v&1) {d->starts++;d->status=NMCU_CONV_BUSY;d->remaining=2;}
  if(v&2) {d->starts++;d->status=NMCU_DMA_BUSY;d->remaining=2;}
 } else if(a>=0x1000 && a<0x1100) d->mem[(a-0x1000)/4]=v;
 else if(a>=0x10 && a<=0x34)d->reg[a/4]=v;
 else return 1;
 return check_fail(d,a,true)?d->fail_code:0;
}
static void fake_wait(void *ctx) { ((fake_device *)ctx)->yields++; }
int main(void) {
 fake_device d={0};nmcu_host h={0};uint32_t status=0,value=0;unsigned before;
 nmcu_bus bus={.context=&d,.read32=fake_read,.write32=fake_write,.poll_wait=fake_wait};
 assert(nmcu_host_init(NULL,bus,64)==NMCU_EINVAL);
 assert(nmcu_host_init(&h,bus,0)==NMCU_EINVAL);
 assert(nmcu_host_init(&h,bus,15361)==NMCU_EINVAL);
 assert(nmcu_host_init(&h,bus,64)==NMCU_OK);
 d.identity=0x5345494e;assert(nmcu_probe(&h)==NMCU_OK);
 d.identity=0;assert(nmcu_probe(&h)==NMCU_EIDENTITY);d.identity=0x5345494e;
 assert(nmcu_scratch_write(&h,63,0xdeadbeef)==NMCU_OK);
 assert(nmcu_scratch_read(&h,63,&value)==NMCU_OK && value==0xdeadbeef);
 before=d.calls;assert(nmcu_scratch_write(&h,64,9)==NMCU_EINVAL && d.calls==before);
 assert(nmcu_scratch_read(&h,0,NULL)==NMCU_EINVAL);
 assert(nmcu_start_copy(&h,0,1,3)==NMCU_EINVAL);
 assert(nmcu_start_copy(&h,63,0,2)==NMCU_EINVAL);
 d.status=NMCU_CONV_BUSY;assert(nmcu_start_copy(&h,0,16,4)==NMCU_EBUSY);
 d.status=0;assert(nmcu_start_copy(&h,0,16,4)==NMCU_OK);
 assert(d.reg[0x2c/4]==0 && d.reg[0x30/4]==16 && d.reg[0x34/4]==4);
 assert(nmcu_wait(&h,NMCU_DMA,3,&status)==NMCU_OK && (status&NMCU_DMA_DONE));
 assert(nmcu_clear(&h,false,true)==NMCU_OK && !(d.status&NMCU_DMA_DONE));
 nmcu_conv_job j={.input_base=16,.weight_base=8,.output_base=32,.samples=4,.taps=2,
                  .multiplier=-3,.shift=5,.output_zero_point=-7,.relu=true};
 assert(nmcu_start_convolution(&h,&j)==NMCU_OK);
 assert(d.reg[0x10/4]==16 && d.reg[0x14/4]==8 && d.reg[0x18/4]==32);
 assert(d.reg[0x24/4]==(uint32_t)-3 && d.reg[0x28/4]==0x1f905u);
 assert(nmcu_wait(&h,NMCU_CONV,3,&status)==NMCU_OK && (status&NMCU_CONV_DONE));
 assert(nmcu_clear(&h,true,false)==NMCU_OK);
 before=d.calls;j.output_base=16;
 assert(nmcu_start_convolution(&h,&j)==NMCU_EINVAL && d.calls==before);j.output_base=32;
 j.samples=UINT32_MAX;assert(nmcu_start_convolution(&h,&j)==NMCU_EINVAL);j.samples=4;
 j.shift=64;assert(nmcu_start_convolution(&h,&j)==NMCU_EINVAL);j.shift=5;
 before=d.starts;d.fail_address=0x20;d.fail_code=-1;
 assert(nmcu_start_convolution(&h,&j)==NMCU_EIO && d.starts==before);
 d.fail_address=8;d.fail_after=true;
 assert(nmcu_start_convolution(&h,&j)==NMCU_EIO && d.starts==before+1); /* no retry */
 d.fail_code=0;d.fail_after=false;d.stuck=true;before=d.polls;
 unsigned before_yields=d.yields;
 assert(nmcu_wait(&h,NMCU_CONV,3,&status)==NMCU_ETIMEOUT && d.polls==before+3 && d.yields==before_yields+2);
 assert(nmcu_wait(&h,NMCU_CONV,0,NULL)==NMCU_EINVAL);
 assert(nmcu_wait(&h,(nmcu_engine)7,1,NULL)==NMCU_EINVAL);
 d.stuck=false;d.fail_operation=true;d.remaining=1;d.status=NMCU_CONV_BUSY;
 assert(nmcu_wait(&h,NMCU_CONV,2,&status)==NMCU_EDEVICE && (status&NMCU_CONV_ERROR));
 d.fail_address=4;d.fail_code=1;assert(nmcu_status(&h,&status)==NMCU_EDEVICE);
 d.fail_code=-1;assert(nmcu_status(&h,&status)==NMCU_EIO);
 assert(nmcu_clear(&h,false,false)==NMCU_EINVAL);
 puts("PASS portable host driver: bounds, commands, errors, no retry, polling");
 return 0;
}
