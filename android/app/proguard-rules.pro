# ML Kit discovers its registrars by name and calls their constructors reflectively.
-keep,allowoptimization class com.google.mlkit.** implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
