/*
* Copyright (C) 2013 - 2016  Xilinx, Inc.  All rights reserved.
*
* Permission is hereby granted, free of charge, to any person
* obtaining a copy of this software and associated documentation
* files (the "Software"), to deal in the Software without restriction,
* including without limitation the rights to use, copy, modify, merge,
* publish, distribute, sublicense, and/or sell copies of the Software,
* and to permit persons to whom the Software is furnished to do so,
* subject to the following conditions:
*
* The above copyright notice and this permission notice shall be included
* in all copies or substantial portions of the Software.
*
* THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
* IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
* FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
* IN NO EVENT SHALL XILINX  BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
* WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
* CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
*
* Except as contained in this notice, the name of the Xilinx shall not be used
* in advertising or otherwise to promote the sale, use or other dealings in this
* Software without prior written authorization from Xilinx.
*
*/

#include <stdio.h>
#include <stdlib.h>
#include <stdint.h> 
#include <unistd.h> 
#include <fcntl.h> 
#include <sys/ioctl.h>
#include <linux/types.h> 

#include "blinky.h" 

struct dcr_ioctl{
	uint32_t dcr_data; 
	uint32_t dcr_valaddr; 
}; 

struct print_ioctl{
	size_t len; 
	char buf[128]; 
}; 

#define DCR_WRITE _IOW('k','a', struct dcr_ioctl)
#define DCR_READ _IOR('k','b', struct dcr_ioctl)
#define PRINT _IOW('k','c', struct print_ioctl) 

#define BUSY_BIT 14
#define RESET_BIT 13
#define VALID_BIT 12



int main(int argc, char **argv)
{
    printf("Hello World!\n");
    // aprire il Device
    int fd = open("/dev/vortex", O_RDWR); 
    if (fd < 0) {
	printf("Vortex device could not be opened\n"); 
	return -1; 
    } 	    

    // Caricare il kernel e verifica
    off_t offset = 0x80000; 

    ssize_t bytes_written = pwrite(fd, blinky_bin, blinky_bin_len, offset);
    if(bytes_written != blinky_bin_len){
	printf("Not all bytes from blinky.h were written to BRAM\n"); 
	return -1; 
    } 

    // verifica
    unsigned char* buffer = malloc(blinky_bin_len); 
    pread(fd, buffer, blinky_bin_len, offset);
    
    for(int i=0; i<blinky_bin_len; i++){ 
	if(blinky_bin[i] != buffer[i]){
           printf("%d-byte is different\n", i);
   	   return -1; 	   
	}
    }; 	

    printf("BRAM write was succesfull\n"); 
    
    // Scrittura nei registri DCR
    struct dcr_ioctl data_dcr; 
    
    // first write - STARTUP_ADDRESS 1 (63:32) 
    data_dcr.dcr_data = 0; 
    data_dcr.dcr_valaddr = (1 << RESET_BIT) | (1 << VALID_BIT) | 0x002;
    ioctl(fd, DCR_WRITE, &data_dcr);
	
    // verifica 
    ioctl(fd, DCR_READ, &data_dcr); 
    printf("DCR_DATA: %0x\n", data_dcr.dcr_data); 
    printf("DCR_valaddr: %0x\n", data_dcr.dcr_valaddr);  


    // second write - STARTUP_ADDRESS 0 (31:0) 
    data_dcr.dcr_data = 0xA0080000; 
    data_dcr.dcr_valaddr = (1 << RESET_BIT) | (1 << VALID_BIT) | 0x001;  
    ioctl(fd,DCR_WRITE, &data_dcr); 
  
    ioctl(fd, DCR_READ, &data_dcr); 
    printf("DCR_DATA: %0x\n", data_dcr.dcr_data); 
    printf("DCR_valaddr: %0x\n", data_dcr.dcr_valaddr);  

    // Release Reset and Valid 
    data_dcr.dcr_valaddr = 0;  
    ioctl(fd,DCR_WRITE, &data_dcr); 
  
    ioctl(fd, DCR_READ, &data_dcr); 
    printf("DCR_DATA: %0x\n", data_dcr.dcr_data); 
    printf("DCR_valaddr: %0x\n", data_dcr.dcr_valaddr);  

    // BUSY bit 
    ioctl(fd, DCR_READ, &data_dcr); 
    uint32_t val = data_dcr.dcr_valaddr; 
    printf("Busy bit is: %d\n", val >> 14 & 0x1); 


    // Scrittura in console
    struct print_ioctl p;  
    const char *str = "Hello from User-space!\n"; 
    p.len = snprintf(p.buf, 128, "%s", str);
    ioctl(fd, PRINT, &p); 

    // now you need to read on /dev/ttyUSB2

    close(fd); 

    return 0;
}
