#!/bin/bash
# Experimental, process-only Unity Input System 1.3.0 compatibility fix.
set -euo pipefail
ROOT="$HOME/Library/Application Support/Steam/steamapps/common/Touhou Mystia Izakaya"
EXE="$ROOT/TMI.app/Contents/MacOS/Touhou Mystia Izakaya"
WORK="$HOME/mystia-pad-fix"
mkdir -p "$WORK"
[[ -f "$EXE" ]] || { echo "Game executable not found: $EXE"; exit 1; }
if ! xcode-select -p >/dev/null 2>&1; then
  echo 'Install Apple Command Line Tools first: xcode-select --install'; exit 1
fi
cat > "$WORK/fix.c" <<'C'
#include <stdio.h>
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include <dlfcn.h>
#include <dispatch/dispatch.h>
#include <mach-o/dyld.h>

#define LOG(...) do { fprintf(stderr,"[MystiaPadFix] "); fprintf(stderr,__VA_ARGS__); fputc('\n',stderr); fflush(stderr); } while(0)
static const char layout[] =
 "{\"name\":\"MystiaLegacyXboxBT\",\"extend\":\"XboxOneGampadMacOSWireless\",\"controls\":["
 "{\"name\":\"buttonWest\",\"offset\":14,\"bit\":2,\"sizeInBits\":1},"
 "{\"name\":\"buttonNorth\",\"offset\":14,\"bit\":3,\"sizeInBits\":1},"
 "{\"name\":\"leftShoulder\",\"offset\":14,\"bit\":4,\"sizeInBits\":1},"
 "{\"name\":\"rightShoulder\",\"offset\":14,\"bit\":5,\"sizeInBits\":1},"
 "{\"name\":\"select\",\"offset\":14,\"bit\":6,\"sizeInBits\":1},"
 "{\"name\":\"start\",\"offset\":14,\"bit\":7,\"sizeInBits\":1},"
 "{\"name\":\"leftStickPress\",\"offset\":15,\"bit\":0,\"sizeInBits\":1},"
 "{\"name\":\"rightStickPress\",\"offset\":15,\"bit\":1,\"sizeInBits\":1}]}";
static void *handle;
static int attempts;
static void *(*domain_get)(void);
static void *(*thread_attach)(void *);
static const void **(*domain_get_assemblies)(const void *, size_t *);
static const void *(*assembly_get_image)(const void *);
static const char *(*image_get_name)(const void *);
static void *(*class_from_name)(const void *, const char *, const char *);
static const void *(*class_get_method_from_name)(void *,const char *,int);
static void *(*runtime_invoke)(const void *,void *,void **,void **);
static void *(*string_new)(const char *);
static void *(*object_get_class)(void *);
static const char *(*class_get_name)(void *);
static int resolve(void) {
 if (!handle) {
  for (uint32_t i=0;i<_dyld_image_count();i++) {
   const char *p=_dyld_get_image_name(i);
   if (p && strstr(p,"/GameAssembly.dylib")) { handle=dlopen(p,RTLD_LAZY|RTLD_NOLOAD); break; }
  }
 }
 if (!handle) return 0;
 #define GET(n) do { n=(__typeof__(n))dlsym(handle,"il2cpp_" #n); if(!n){LOG("Missing symbol il2cpp_%s",#n);return -1;} } while(0)
 GET(domain_get);GET(thread_attach);GET(domain_get_assemblies);GET(assembly_get_image);GET(image_get_name);GET(class_from_name);GET(class_get_method_from_name);GET(runtime_invoke);GET(string_new);GET(object_get_class);GET(class_get_name);
 #undef GET
 return 1;
}
static void attempt(void);
static void retry(void){
 if(attempts<30) dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC),dispatch_get_main_queue(),^{attempt();});
 else LOG("Timed out; no changes applied. Check controller connection and logs.");
}
static void attempt(void){
 ++attempts;
 int rc=resolve();
 if(rc<0)return;
 if(!rc){if(attempts==1)LOG("Waiting for GameAssembly");retry();return;}
 void *domain=domain_get();
 if(!domain){retry();return;}
 if(!thread_attach(domain)){LOG("Thread attach failed");return;}
 size_t count=0;
 const void **assemblies=domain_get_assemblies(domain,&count);
 const void *image=NULL;
 for(size_t i=0;assemblies && i<count;i++){
  const void *candidate=assembly_get_image(assemblies[i]);
  const char *name=candidate?image_get_name(candidate):NULL;
  if(name && (!strcmp(name,"Unity.InputSystem.dll") || !strcmp(name,"Unity.InputSystem"))){image=candidate;break;}
 }
 if(!image){if(attempts==1)LOG("Waiting for Unity.InputSystem");retry();return;}
 void *system=class_from_name(image,"UnityEngine.InputSystem","InputSystem");
 void *gamepad=class_from_name(image,"UnityEngine.InputSystem","Gamepad");
 if(!system || !gamepad){LOG("InputSystem/Gamepad type unavailable");return;}
 const void *current=class_get_method_from_name(gamepad,"get_current",0);
 const void *override=class_get_method_from_name(system,"RegisterLayoutOverride",2);
 if(!current || !override){LOG("Required managed method missing (possibly stripped)");return;}
 void *exc=NULL;
 void *pad=runtime_invoke(current,NULL,NULL,&exc);
 if(exc || !pad){if(attempts==1 || attempts%5==0)LOG("Waiting for Gamepad.current; press A in the game");retry();return;}
 void *klass=object_get_class(pad);
 const char *name=klass?class_get_name(klass):NULL;
 LOG("Gamepad.current type: %s",name?name:"unknown");
 if(!name || strcmp(name,"XboxOneGampadMacOSWireless")){LOG("Not the expected Xbox HID class; no override applied");retry();return;}
 void *json=string_new(layout);
 if(!json){LOG("Could not allocate layout string");return;}
 void *args[2]={json,NULL};
 exc=NULL;
 runtime_invoke(override,NULL,args,&exc);
 if(exc){LOG("RegisterLayoutOverride threw a managed exception. No further attempts this launch.");return;}
 LOG("RegisterLayoutOverride returned successfully. Test all buttons; success is not yet verified.");
}
__attribute__((constructor)) static void init(void){
 LOG("Experimental x86_64 library loaded; initial attempt in 10 seconds");
 dispatch_after(dispatch_time(DISPATCH_TIME_NOW,10*NSEC_PER_SEC),dispatch_get_main_queue(),^{attempt();});
}
C
clang -arch x86_64 -dynamiclib -fblocks -O2 -Wall -Wextra "$WORK/fix.c" -o "$WORK/libMystiaPadFix.dylib"
codesign --force --sign - "$WORK/libMystiaPadFix.dylib"
file "$WORK/libMystiaPadFix.dylib"
if [[ "${1:-}" == "--build-only" ]]; then exit 0; fi
cd "$ROOT"
echo 'Starting experimental fix. Keep Steam open, use Xbox Bluetooth mode, and press A at the main menu.'
DYLD_INSERT_LIBRARIES="$WORK/libMystiaPadFix.dylib" SteamAppId=1584090 SteamGameId=1584090 "$EXE" 2>&1 | tee "$WORK/run.log"
