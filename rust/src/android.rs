//! Android gives MIDI and audio devices only to code that holds the app's context.

use jni_sys::{JNIEnv, JavaVM, jclass, jobject};
use std::ptr;

/// Called once by `MainActivity`, before Flutter starts.
///
/// # Safety
/// Called by the Java virtual machine.
#[unsafe(no_mangle)]
pub unsafe extern "system" fn Java_org_openbeatbox_open_1beatbox_MainActivity_attachEngine(
    env: *mut JNIEnv,
    _class: jclass,
    context: jobject,
) {
    let mut vm: *mut JavaVM = ptr::null_mut();
    unsafe {
        let functions = &(**env).v1_6;
        (functions.GetJavaVM)(env, &mut vm);
        let context = (functions.NewGlobalRef)(env, context);
        ndk_context::initialize_android_context(vm.cast(), context.cast());
    }
}
