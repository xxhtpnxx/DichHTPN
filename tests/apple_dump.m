#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <dlfcn.h>
int main(void){ dlopen("/System/Library/PrivateFrameworks/Translation.framework/Translation",RTLD_NOW)||dlopen("/System/Library/Frameworks/Translation.framework/Translation",RTLD_NOW); if(dlerror())puts("dlerr");
 for(NSString*n in @[@"_LTTranslator",@"_LTTranslationRequest",@"_LTBatchTextTranslationRequest",@"_LTTextTranslationRequest",@"_LTParagraphTranslationRequest",@"_LTTranslationParagraph",@"_LTLocalePair",@"_LTParagraphResult",@"_LTTranslationResult",@"_LTBilingualTranslation",@"_LTTranslationCandidate",@"_LTTranslation",@"_LTTranslationSession",@"_LTServerRequest"]){ Class c=NSClassFromString(n); printf("\n@@ %s %s : %s\n",n.UTF8String,c?class_getImageName(c):"NONE",c&&class_getSuperclass(c)?class_getName(class_getSuperclass(c)):""); if(!c)continue;
  for(int k=0;k<2;k++){unsigned m;Method*l=class_copyMethodList(k?object_getClass(c):c,&m);for(unsigned i=0;i<m;i++)printf("%c %s  %s\n",k?'+':'-',sel_getName(method_getName(l[i])),method_getTypeEncoding(l[i]));}}}
