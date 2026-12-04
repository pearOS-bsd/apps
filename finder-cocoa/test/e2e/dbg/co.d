#pragma D option quiet
#pragma D option bufsize=512m
#pragma D option switchrate=1sec
fbt::copyout_nosmap_std:entry,fbt::copyout_smap_std:entry,fbt::copyout_nosmap_erms:entry,fbt::copyout_smap_erms:entry,fbt::copyout_nofault:entry /pid == $1/ { printf("CO %d %x %d tid%d\n", walltimestamp, arg1, arg2, tid); stack(6); }
fbt::suword32_nosmap:entry,fbt::suword32_smap:entry,fbt::suword_nosmap:entry,fbt::suword_smap:entry,fbt::suword16_nosmap:entry,fbt::suword16_smap:entry,fbt::subyte:entry /pid == $1/ { printf("SW %d %x tid%d\n", walltimestamp, arg0, tid); stack(4); }
fbt::sys_mmap:entry /pid == $1/ { self->mm = arg1; }
fbt::sys_mmap:return /pid == $1 && self->mm/ { printf("MM %d ret %x len %x hint %x fl %x err %d tid%d\n", walltimestamp, curthread->td_uretoff.tdu_retval[0], ((struct mmap_args *)self->mm)->len, (uintptr_t)((struct mmap_args *)self->mm)->addr, ((struct mmap_args *)self->mm)->flags, arg1, tid); self->mm = 0; }
fbt::vm_map_remove:entry /pid == $1 && arg1 < 0x800000000000/ { printf("RM %d %x %x tid%d\n", walltimestamp, arg1, arg2, tid); stack(6); }
fbt::sys_mprotect:entry /pid == $1/ { printf("MP %d %x %x tid%d\n", walltimestamp, (uintptr_t)((struct mprotect_args *)arg1)->addr, ((struct mprotect_args *)arg1)->len, tid); }
