/* The sound slider's level, through the property the Mac's volume controls use: kAudioHardwareServiceDeviceProperty_VirtualMainVolume ('vmvc') of the default output device of CoreAudio. */
#ifndef CCAUDIO_H
#define CCAUDIO_H
void *ccaudio_framework(void);	/* dlopen of CoreAudio, NULL where there is no audio daemon */
int ccaudio_volume_get(double *v);	/* 0..1; 0 when there is no CoreAudio, no output or no volume on it (the caller then has mixer(8)) */
int ccaudio_volume_set(double v);	/* 1 done; a level above zero unmutes, zero mutes, as the volume keys do */
int ccaudio_output_name(char *name, unsigned long size);	/* the name the banner shows: of the output's data source ("Speakers"), else of the device */
#endif
