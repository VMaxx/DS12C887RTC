# DS12C887RTC
Commodore 64 Geos driver for DS12C887 Real time clock

I used Claude to create a C64 GEOS driver that will use the real time clock that is included with the VICE emulator.  This is helpful so that when you boot the GEOS disk it will give you the current date and time of your host machine and transfer it to the emulator for GEOS to read.

# Specifications
It is setup to use $DE00 as the base address for the cartridge and $DE01 as the dataport.

# Build
```64tass --nostart -o ds12c887rtc.cvt ds12c887rtc.asm```

The output is a GEOS Convert (.cvt) file. Import it into a disk image with DirMaster, convert it with geoConvert/Convert 2.5 under GEOS, or add it to a .d64 with:  
```python cvt2d64.py ds12c887rtc.cvt your-boot-disk.d64```

I have provided a D64 so that you can copy the driver to your GEOS boot disk and when you reboot, if you have the cartridge enabled, it will give you the correct date.

# Emulation
For VICE the command line switch is -ds12c887rtc to enable the cartridge.

If you're using C64 Forever it was not available in my configuration to toggle.  When it is enabled in the ini file it will enable the cartridge for all C64 X64.exe calls.  To do that you must put the following in your x64-c.ini file located typically in C:\Program Files (x86)\Cloanto\C64 Forever\Player\Plugins\VICEPlugin
```
[C64]
Drive8Type=0
DriveTrueEmulation=1
DS12C887RTC=1
DS12C887RTCbase=56832
DS12C887RTCRunMode=1
```
