#include "nmcu_frame.h"
#include <stddef.h>
#include <string.h>
uint16_t nmcu_frame_crc16(const uint8_t *data,unsigned length) {
 uint16_t crc=0xffffu;
 if(!data && length)return 0;
 for(unsigned i=0;i<length;i++) {
  crc^=(uint16_t)((uint16_t)data[i]<<8);
  for(unsigned b=0;b<8;b++) crc=(crc&0x8000u)?(uint16_t)((crc<<1)^0x1021u):(uint16_t)(crc<<1);
 }
 return crc;
}
static int transaction(nmcu_frame_transport *t,uint8_t op,uint16_t address,uint32_t *value) {
 uint8_t req[NMCU_FRAME_SIZE]={0},resp[NMCU_FRAME_SIZE]={0};
 if(!t || !t->exchange || !value)return -1;
 uint8_t seq=t->next_sequence++;
 req[0]=0xa5;req[1]=1;req[2]=op;req[3]=seq;req[4]=(uint8_t)(address>>8);req[5]=(uint8_t)address;
 if(op==2) {req[6]=(uint8_t)(*value>>24);req[7]=(uint8_t)(*value>>16);req[8]=(uint8_t)(*value>>8);req[9]=(uint8_t)*value;}
 uint16_t crc=nmcu_frame_crc16(req,14);req[14]=(uint8_t)(crc>>8);req[15]=(uint8_t)crc;
 if(t->exchange(t->context,req,resp)!=0)return -1;
 crc=nmcu_frame_crc16(resp,14);
 if(resp[0]!=0x5a || resp[1]!=1 || resp[3]!=seq || resp[14]!=(uint8_t)(crc>>8) || resp[15]!=(uint8_t)crc)return -1;
 for(unsigned i=8;i<14;i++)if(resp[i]!=0)return -1;
 if(resp[2]==1 || resp[2]==2)return 1;
 if(resp[2]!=0)return -1;
 if(op==1)*value=((uint32_t)resp[4]<<24)|((uint32_t)resp[5]<<16)|((uint32_t)resp[6]<<8)|resp[7];
 return 0;
}
int nmcu_frame_read32(void *context,uint16_t address,uint32_t *value) {
 return transaction((nmcu_frame_transport *)context,1,address,value);
}
int nmcu_frame_write32(void *context,uint16_t address,uint32_t value) {
 return transaction((nmcu_frame_transport *)context,2,address,&value);
}
