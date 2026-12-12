/* Godot owns the packed arrays. Only this ABI adapter handles Variant lifetimes.
 * Build against the interface emitted by the Godot executable used for the project. */
#include "gdextension_interface.h"
#include <stddef.h>
#include <stdint.h>
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wtsapi32.h>

typedef struct { const void *data; size_t len; } Buffer;
typedef struct { float x, y, z; } XYZ;
extern size_t cloth_pose(const Buffer *, XYZ *);
extern size_t cloth_nearby(const Buffer *, int32_t *);
extern size_t cloth_contact(const Buffer *, double *);
extern size_t cloth_contact_nearby(const Buffer *, double *);
extern void cloth_cuff(const Buffer *, XYZ *);

/* Godot single-precision, 64-bit ABI: packed arrays take 16 bytes, Vector3 12,
 * StringName and String 8. Give each temporary room and pointer alignment. */
typedef union { uint64_t align; unsigned char storage[24]; } Value;
typedef GDExtensionVariantType Type;
#define I GDEXTENSION_VARIANT_TYPE_INT
#define V GDEXTENSION_VARIANT_TYPE_VECTOR3
#define AI GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY
#define AF GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY
#define AD GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY
#define AV GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR3_ARRAY
#define AW GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR4_ARRAY
#define AB GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY
#define UV GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY
#define AC GDEXTENSION_VARIANT_TYPE_PACKED_COLOR_ARRAY
#define ARRAY GDEXTENSION_VARIANT_TYPE_ARRAY
typedef int Batch(const Buffer *, void *);
extern Batch morph_vertices, taper_locks, meadow_grid, heightfield_tile, island_grid, offshore_mesh, grass_tile, island_grass, bind_cloth, cloth_groups, portrait_png, glyph_rgba, sdf_surface, gaussian_sort;
enum { POSE, NEARBY, CONTACT, CUFF, CONTACT_NEARBY, REMOTE_SESSION };
typedef struct {
    const char *name; int count; Type result; Type args[8]; const char *names[8];
    Batch *batch; Type outputs[6];
} Method;
static const Method methods[] = {
    {"pose",5,AV,{AI,AI,AW,AV,AI},{"starts","joints","influences","palette","triangles"}},
    {"nearby",5,AI,{AV,AI,AI,AV,I},{"mesh","owners","order","probes","side"}},
    {"contact",8,AD,{AV,AI,AI,AV,AF,I,AI,AF},{"mesh","triangles","owners","probes","radii","side","faces","gains"}},
    {"cuff_push",5,V,{AV,AI,AI,AV,AF},{"mesh","triangles","faces","probes","radii"}},
    {"contact_nearby",8,AD,{AV,AI,AI,AV,AF,I,AI,AF},{"mesh","triangles","owners","probes","radii","order","gains"}},
    {"windows_remote_session",0,I},
    {"morph_vertices",3,ARRAY,{AV,AD,I},{"vertices","settings","role"},morph_vertices,{AV}},
    {"taper_locks",2,ARRAY,{AV,UV},{"vertices","uv"},taper_locks,{AV}},
    {"heightfield_tile",3,ARRAY,{AF,AI,AF},{"heights","grid_and_tile","origin_spacing_bed"},heightfield_tile,{AV,AV,AI}},
    {"meadow_grid",1,ARRAY,{I},{"mountain"},meadow_grid,{AV,AV,AC,AI}},
    {"island_grid",6,ARRAY,{I,AD,UV,UV,AD,I},{"half_cells","shape","west_bends","east_bends","crossings","collision_faces"},island_grid,{AV,AV,AC,AI,AV}},
    {"offshore_mesh",2,ARRAY,{AW,AD},{"islands","water_level"},offshore_mesh,{AV,AV,AC,AI}},
    {"grass_tile",4,ARRAY,{I,I,I,I},{"column","row","state","next_state"},grass_tile,{AF,AB}},
    {"island_grass",7,ARRAY,{AF,I,AD,UV,UV,AW,AW},{"transforms","zones","shape","west_bends","east_bends","bridges","clearings"},island_grass,{AF}},
    {"bind_cloth",8,ARRAY,{AV,AI,AI,AF,AI,AV,I,I},{"vertices","indices","binds","weights","joints","bind_palette","vertex_base","influence_base"},bind_cloth,{AI,AI,AW,AI,AI,AI}},
    {"cloth_groups",1,ARRAY,{AI},{"face_cells"},cloth_groups,{AI,AI,AI,AI}},
    {"portrait_png",3,ARRAY,{AB,I,I},{"rgba","width","height"},portrait_png,{AB}},
    {"glyph_rgba",4,ARRAY,{UV,AI,I,I},{"points","polygon_ends","size","grid_scale"},glyph_rgba,{AB}},
    {"sdf_surface",3,ARRAY,{AI,AF,AF},{"nodes","parameters","bounds_and_step"},sdf_surface,{AV,AV,UV}},
    {"gaussian_sort",2,ARRAY,{AF,AF},{"records","depth_axis"},gaussian_sort,{AF}}
};

#define INTERFACES(X) \
    X(PackedByteArrayOperatorIndexConst, read_bytes, "packed_byte_array_operator_index_const") \
    X(PackedFloat64ArrayOperatorIndexConst, read_doubles, "packed_float64_array_operator_index_const") \
    X(PackedVector2ArrayOperatorIndexConst, read_uv, "packed_vector2_array_operator_index_const") \
    X(PackedColorArrayOperatorIndex, write_colors, "packed_color_array_operator_index") \
    X(PackedFloat32ArrayOperatorIndex, write_floats, "packed_float32_array_operator_index") \
    X(PackedVector4ArrayOperatorIndex, write_vec4, "packed_vector4_array_operator_index") \
    X(PackedByteArrayOperatorIndex, write_bytes, "packed_byte_array_operator_index") \
    X(ArrayOperatorIndex, array_slot, "array_operator_index") \
    X(StringNameNewWithLatin1Chars, make_name, "string_name_new_with_latin1_chars") \
    X(VariantGetPtrDestructor, get_dtor, "variant_get_ptr_destructor") \
    X(VariantGetPtrConstructor, get_ctor, "variant_get_ptr_constructor") \
    X(GetVariantFromTypeConstructor, get_from, "get_variant_from_type_constructor") \
    X(GetVariantToTypeConstructor, get_to, "get_variant_to_type_constructor") \
    X(VariantGetType, variant_type, "variant_get_type") \
    X(VariantDestroy, destroy_variant, "variant_destroy") \
    X(VariantGetPtrBuiltinMethod, builtin, "variant_get_ptr_builtin_method") \
    X(ClassdbRegisterExtensionClass6, register_class, "classdb_register_extension_class6") \
    X(ClassdbRegisterExtensionClassMethod, register_method, "classdb_register_extension_class_method") \
    X(ClassdbUnregisterExtensionClass, unregister_class, "classdb_unregister_extension_class") \
    X(PackedInt32ArrayOperatorIndexConst, read_ints, "packed_int32_array_operator_index_const") \
    X(PackedFloat32ArrayOperatorIndexConst, read_floats, "packed_float32_array_operator_index_const") \
    X(PackedVector3ArrayOperatorIndexConst, read_vectors, "packed_vector3_array_operator_index_const") \
    X(PackedVector4ArrayOperatorIndexConst, read_weights, "packed_vector4_array_operator_index_const") \
    X(PackedInt32ArrayOperatorIndex, write_ints, "packed_int32_array_operator_index") \
    X(PackedFloat64ArrayOperatorIndex, write_doubles, "packed_float64_array_operator_index") \
    X(PackedVector3ArrayOperatorIndex, write_vectors, "packed_vector3_array_operator_index") \
    X(PackedVector2ArrayOperatorIndex, write_uv, "packed_vector2_array_operator_index")
#define DECLARE(type, name, symbol) static GDExtensionInterface##type name;
INTERFACES(DECLARE)
static GDExtensionClassLibraryPtr library;
static Value class_name;
typedef struct {
    GDExtensionPtrBuiltInMethod size, resize;
    GDExtensionPtrConstructor init;
    GDExtensionPtrDestructor destroy;
    GDExtensionVariantFromTypeConstructorFunc from;
    GDExtensionTypeFromVariantConstructorFunc to;
} TypeAPI;
static TypeAPI api[GDEXTENSION_VARIANT_TYPE_VARIANT_MAX];

static Buffer input_view(Type t, const void *raw) {
    if (t == I) return (Buffer){raw, 1};
    int64_t count = 0;
    api[t].size((void *)raw, NULL, &count, 0);
    if (!count) return (Buffer){NULL, 0};
    const void *data = NULL;
    switch (t) {
        case AB: data = read_bytes(raw, 0); break;
        case AD: data = read_doubles(raw, 0); break;
        case UV: data = read_uv(raw, 0); break;
        case AI: data = read_ints(raw, 0); break;
        case AF: data = read_floats(raw, 0); break;
        case AV: data = read_vectors(raw, 0); break;
        case AW: data = read_weights(raw, 0); break;
        default: break;
    }
    return (Buffer){data, (size_t)count};
}

static int64_t resize(Type t, void *array, int64_t count) {
    const void *args[] = {&count};
    int64_t error = 0;
    api[t].resize(array, args, &error, 1);
    return error;
}

/* A batch writes directly into Godot-owned packed arrays, including on the first call. */
typedef struct {
    const Method *method;
    Value slots[6];
    size_t lengths[6];
    int count;
} Output;

static int windows_remote_session(void) {
    if (GetSystemMetrics(SM_REMOTESESSION)) return 1;
    LPWSTR value = NULL;
    DWORD length = 0;
    if (!WTSQuerySessionInformationW(WTS_CURRENT_SERVER_HANDLE, WTS_CURRENT_SESSION,
                                    WTSClientProtocolType, &value, &length)) return 0;
    int remote = length >= sizeof(USHORT) && *(const USHORT *)value == 2;
    WTSFreeMemory(value);
    return remote;
}

void *morph_buffer(Output *out, int slot, size_t count) {
    if (slot != out->count || slot < 0 || slot >= 6 || !out->method->outputs[slot]) return NULL;
    Type t = out->method->outputs[slot];
    Value *v = &out->slots[slot];
    api[t].init(v, NULL);
    out->count++;
    out->lengths[slot] = count;
    if (resize(t, v, (int64_t)count) || !count) return NULL;
    switch (t) {
        case AB: return write_bytes(v, 0);
        case AF: return write_floats(v, 0);
        case AI: return write_ints(v, 0);
        case AV: return write_vectors(v, 0);
        case AW: return write_vec4(v, 0);
        case AC: return write_colors(v, 0);
        case UV: return write_uv(v, 0);
        default: return NULL;
    }
}

void morph_trim(Output *out, int slot, size_t count) {
    if (slot >= 0 && slot < out->count && count < out->lengths[slot])
        resize(out->method->outputs[slot], &out->slots[slot], (int64_t)count);
}

static void ptrcall(void *userdata, GDExtensionClassInstancePtr instance,
                    const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
    (void)instance;
    const Method *m = userdata;
    if (m == &methods[REMOTE_SESSION]) {
        *(int64_t *)result = windows_remote_session();
        return;
    }
    Buffer in[8];
    for (int i = 0; i < m->count; ++i) in[i] = input_view(m->args[i], args[i]);
    if (m->batch) {
        Output out = {.method = m};
        int ok = m->batch(in, &out);
        int n = ok ? out.count : 0;
        if (resize(ARRAY, result, n)) n = 0;
        for (int i = 0; i < out.count; ++i) {
            Type t = m->outputs[i];
            if (i < n) {
                void *slot = array_slot(result, i);
                destroy_variant(slot);
                api[t].from(slot, &out.slots[i]);
            }
            api[t].destroy(&out.slots[i]);
        }
        return;
    }
    if (m == &methods[CUFF]) { cloth_cuff(in, result); return; }
    size_t capacity = 6;
    if (m == &methods[POSE]) capacity = in[0].len ? in[0].len-1 + 2*(in[4].len/3) : 0;
    if (m == &methods[NEARBY]) capacity = in[2].len;
    if (resize(m->result, result, (int64_t)capacity) || !capacity) return;
    size_t written;
    if (m == &methods[POSE]) written = cloth_pose(in, write_vectors(result, 0));
    else if (m == &methods[NEARBY]) written = cloth_nearby(in, write_ints(result, 0));
    else if (m == &methods[CONTACT_NEARBY]) written = cloth_contact_nearby(in, write_doubles(result, 0));
    else written = cloth_contact(in, write_doubles(result, 0));
    if (written != capacity) resize(m->result, result, (int64_t)written);
}

static void call(void *userdata, GDExtensionClassInstancePtr instance,
                 const GDExtensionConstVariantPtr *args, GDExtensionInt count,
                 GDExtensionVariantPtr result, GDExtensionCallError *error) {
    const Method *m = userdata;
    if (count != m->count) {
        error->error = count < m->count ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
        error->expected = m->count;
        return;
    }
    for (int i = 0; i < count; ++i) {
        if (variant_type(args[i]) != m->args[i]) {
            error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
            error->argument = i;
            error->expected = m->args[i];
            return;
        }
    }
    Value values[8], output;
    const void *raw[8];
    for (int i = 0; i < count; ++i) {
        api[m->args[i]].to(&values[i], (void *)args[i]);
        raw[i] = &values[i];
    }
    api[m->result].init(&output, NULL);
    ptrcall(userdata, instance, raw, &output);
    destroy_variant(result);
    api[m->result].from(result, &output);
    if (api[m->result].destroy) api[m->result].destroy(&output);
    for (int i = 0; i < count; ++i)
        if (api[m->args[i]].destroy) api[m->args[i]].destroy(&values[i]);
    error->error = GDEXTENSION_CALL_OK;
}

static void free_abstract_instance(void *data, GDExtensionClassInstancePtr instance) { (void)data; (void)instance; }

static void initialize(void *data, GDExtensionInitializationLevel level) {
    (void)data;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    Value size_name, resize_name, parent, empty_name, empty_string;
    make_name(&size_name, "size", 0);
    make_name(&resize_name, "resize", 0);
    const Type types[] = {I, V, AI, AF, AD, AV, AW, AB, UV, AC, ARRAY};
    for (size_t i = 0; i < sizeof(types)/sizeof(types[0]); ++i) {
        Type t = types[i];
        api[t].init = get_ctor(t, 0);
        api[t].destroy = get_dtor(t);
        api[t].to = get_to(t);
        api[t].from = get_from(t);
        if (t != I && t != V) {
            api[t].size = builtin(t, &size_name, 3173160232u);
            api[t].resize = builtin(t, &resize_name, 848867239u);
        }
    }
    GDExtensionPtrDestructor drop_name = get_dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    drop_name(&size_name);
    drop_name(&resize_name);
    make_name(&class_name, "MorphClothKernel", 0);
    make_name(&parent, "Object", 0);
    make_name(&empty_name, "", 0);
    get_ctor(GDEXTENSION_VARIANT_TYPE_STRING, 0)(&empty_string, NULL);
    GDExtensionClassCreationInfo6 cls = {0};
    cls.is_abstract = 1;
    cls.is_exposed = 1;
    cls.free_instance_func = free_abstract_instance;
    register_class(library, &class_name, &parent, &cls);
    for (size_t n = 0; n < sizeof(methods)/sizeof(methods[0]); ++n) {
        const Method *m = &methods[n];
        Value method_name, arg_names[8];
        GDExtensionPropertyInfo properties[8];
        GDExtensionClassMethodArgumentMetadata metadata[8] = {0};
        make_name(&method_name, m->name, 0);
        GDExtensionPropertyInfo ret = {m->result, &empty_name, &empty_name, 0, &empty_string, 6};
        for (int i = 0; i < m->count; ++i) {
            make_name(&arg_names[i], m->names[i], 0);
            properties[i] = (GDExtensionPropertyInfo){m->args[i], &arg_names[i], &empty_name, 0, &empty_string, 6};
        }
        GDExtensionClassMethodInfo info = {0};
        info.name = &method_name;
        info.method_userdata = (void *)m;
        info.call_func = call;
        info.ptrcall_func = ptrcall;
        info.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
        info.has_return_value = 1;
        info.return_value_info = &ret;
        info.argument_count = (uint32_t)m->count;
        info.arguments_info = properties;
        info.arguments_metadata = metadata;
        register_method(library, &class_name, &info);
        for (int i = 0; i < m->count; ++i) drop_name(&arg_names[i]);
        drop_name(&method_name);
    }
    get_dtor(GDEXTENSION_VARIANT_TYPE_STRING)(&empty_string);
    drop_name(&empty_name);
    drop_name(&parent);
}
static void deinitialize(void *data, GDExtensionInitializationLevel level) {
    (void)data;
    if (level == GDEXTENSION_INITIALIZATION_SCENE) {
        unregister_class(library, &class_name);
        get_dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME)(&class_name);
    }
}

__declspec(dllexport) GDExtensionBool morph_cloth_init(GDExtensionInterfaceGetProcAddress get,
                        GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
#define LOAD(type, name, symbol) name = (GDExtensionInterface##type)get(symbol); if (!name) return 0;
    INTERFACES(LOAD)
    library = lib;
    init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    init->initialize = initialize;
    init->deinitialize = deinitialize;
    init->userdata = NULL;
    return 1;
}
