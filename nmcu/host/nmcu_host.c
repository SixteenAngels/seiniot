#include "nmcu_host.h"
#include <stddef.h>

#define REG_ID 0x0000u
#define REG_STATUS 0x0004u
#define REG_COMMAND 0x0008u
#define MEM_BASE 0x1000u
#define MAX_WORDS ((0x10000u-MEM_BASE)/4u)
#define DEVICE_ID 0x5345494eu

static nmcu_result mapped(int result) {
 return result==0?NMCU_OK:(result==1?NMCU_EDEVICE:NMCU_EIO);
}
static bool valid(const nmcu_host *h) {
 return h && h->bus.read32 && h->bus.write32 && h->words>0 && h->words<=MAX_WORDS;
}
static nmcu_result rd(nmcu_host *h,uint16_t reg,uint32_t *value) {
 if(!valid(h) || !value) return NMCU_EINVAL;
 return mapped(h->bus.read32(h->bus.context,reg,value));
}
static nmcu_result wr(nmcu_host *h,uint16_t reg,uint32_t value) {
 if(!valid(h)) return NMCU_EINVAL;
 return mapped(h->bus.write32(h->bus.context,reg,value));
}
static bool within(uint32_t base,uint32_t count,uint32_t cap) {
 return base<cap && (uint64_t)base+count<=cap;
}
static bool overlaps(uint32_t a,uint32_t an,uint32_t b,uint32_t bn) {
 return (uint64_t)a<(uint64_t)b+bn && (uint64_t)b<(uint64_t)a+an;
}
static nmcu_result idle(nmcu_host *h) {
 uint32_t value;nmcu_result r=rd(h,REG_STATUS,&value);
 if(r!=NMCU_OK) return r;
 return (value&(NMCU_CONV_BUSY|NMCU_DMA_BUSY))?NMCU_EBUSY:NMCU_OK;
}
nmcu_result nmcu_host_init(nmcu_host *host,nmcu_bus bus,uint32_t scratch_words) {
 if(!host || !bus.read32 || !bus.write32 || !scratch_words || scratch_words>MAX_WORDS) return NMCU_EINVAL;
 host->bus=bus;host->words=scratch_words;return NMCU_OK;
}
nmcu_result nmcu_probe(nmcu_host *h) {
 uint32_t value;nmcu_result r=rd(h,REG_ID,&value);
 if(r!=NMCU_OK)return r;
 return value==DEVICE_ID?NMCU_OK:NMCU_EIDENTITY;
}
nmcu_result nmcu_status(nmcu_host *h,uint32_t *status) { return rd(h,REG_STATUS,status); }
nmcu_result nmcu_scratch_read(nmcu_host *h,uint32_t index,uint32_t *value) {
 if(!valid(h) || !value || index>=h->words)return NMCU_EINVAL;
 return rd(h,(uint16_t)(MEM_BASE+4u*index),value);
}
nmcu_result nmcu_scratch_write(nmcu_host *h,uint32_t index,uint32_t value) {
 if(!valid(h) || index>=h->words)return NMCU_EINVAL;
 return wr(h,(uint16_t)(MEM_BASE+4u*index),value);
}
nmcu_result nmcu_start_copy(nmcu_host *h,uint32_t source,uint32_t destination,uint32_t words) {
 nmcu_result r;
 if(!valid(h) || !within(source,words,h->words) || !within(destination,words,h->words) ||
    (words && destination>source && (uint64_t)destination<(uint64_t)source+words)) return NMCU_EINVAL;
 if((r=idle(h))!=NMCU_OK)return r;
 if((r=wr(h,0x002cu,source))!=NMCU_OK)return r;
 if((r=wr(h,0x0030u,destination))!=NMCU_OK)return r;
 if((r=wr(h,0x0034u,words))!=NMCU_OK)return r;
 return wr(h,REG_COMMAND,2u);
}
nmcu_result nmcu_start_convolution(nmcu_host *h,const nmcu_conv_job *j) {
 nmcu_result r;uint32_t out_count,format;
 if(!valid(h) || !j || !j->samples || !j->taps || j->taps>j->samples || j->shift>63) return NMCU_EINVAL;
 out_count=j->samples-j->taps+1u;
 if(!within(j->input_base,j->samples,h->words) || !within(j->weight_base,j->taps,h->words) ||
    !within(j->output_base,out_count,h->words) ||
    overlaps(j->output_base,out_count,j->input_base,j->samples) ||
    overlaps(j->output_base,out_count,j->weight_base,j->taps)) return NMCU_EINVAL;
 if((r=idle(h))!=NMCU_OK)return r;
 format=(uint32_t)j->shift|((uint32_t)(uint8_t)j->output_zero_point<<8)|((uint32_t)j->relu<<16);
 if((r=wr(h,0x0010u,j->input_base))!=NMCU_OK)return r;
 if((r=wr(h,0x0014u,j->weight_base))!=NMCU_OK)return r;
 if((r=wr(h,0x0018u,j->output_base))!=NMCU_OK)return r;
 if((r=wr(h,0x001cu,j->samples))!=NMCU_OK)return r;
 if((r=wr(h,0x0020u,j->taps))!=NMCU_OK)return r;
 if((r=wr(h,0x0024u,(uint32_t)j->multiplier))!=NMCU_OK)return r;
 if((r=wr(h,0x0028u,format))!=NMCU_OK)return r;
 return wr(h,REG_COMMAND,1u);
}
nmcu_result nmcu_wait(nmcu_host *h,nmcu_engine engine,uint32_t max_polls,uint32_t *last_status) {
 uint32_t status=0,done,error;nmcu_result r;
 if(!valid(h) || (engine!=NMCU_CONV && engine!=NMCU_DMA) || !max_polls)return NMCU_EINVAL;
 done=(engine==NMCU_CONV)?NMCU_CONV_DONE:NMCU_DMA_DONE;
 error=(engine==NMCU_CONV)?NMCU_CONV_ERROR:NMCU_DMA_ERROR;
 for(uint32_t i=0;i<max_polls;i++) {
  if((r=rd(h,REG_STATUS,&status))!=NMCU_OK)return r;
  if(last_status)*last_status=status;
  if(status&done)return (status&error)?NMCU_EDEVICE:NMCU_OK;
  if(i+1u<max_polls && h->bus.poll_wait)h->bus.poll_wait(h->bus.context);
 }
 return NMCU_ETIMEOUT;
}
nmcu_result nmcu_clear(nmcu_host *h,bool convolution,bool dma) {
 if(!valid(h) || (!convolution && !dma))return NMCU_EINVAL;
 return wr(h,REG_COMMAND,(convolution?4u:0u)|(dma?8u:0u));
}
