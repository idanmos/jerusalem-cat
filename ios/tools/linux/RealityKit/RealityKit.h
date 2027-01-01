// The part of Apple's custom material interface that the shaders use (names from Metal-RealityKit-APIs.pdf).
#pragma once
#include <metal_stdlib>
namespace realitykit {
using namespace metal;
struct Values { vec3 world, model, normal, view; vec4 color; vec2 uv0, uv1; vec4 custom; float time = 0; mat4 toView; const Picture *base, *normalMap, *rough, *metal, *glow, *extra, *shade = nullptr; vec3 offset{0}; float roughScale = 1, metalScale = .727f;
  vec3 oBase{.5}, oGlow{0}, oNormal{0, 0, 1}; float oRough = .5, oMetal = 0, oAO = 1, oSpec = .5, oAlpha = 1; };
struct surface_parameters { Values *v;
  struct U { Values *v; float time() const { return v->time; } float4 custom_parameter() const { return v->custom; } float4x4 world_to_view() const { return v->toView; } } ;
  struct G { Values *v; float3 world_position() const { return v->world; } float3 model_position() const { return v->model; } float4 color() const { return v->color; } float3 normal() const { return v->normal; } float2 uv0() const { return v->uv0; } float2 uv1() const { return v->uv1; } float3 view_direction() const { return v->view; } };
  struct T { Values *v; using Tex = texture2d<half>; Tex base_color() const { return {v->base}; } Tex normal() const { return {v->normalMap}; } Tex roughness() const { return {v->rough}; } Tex metallic() const { return {v->metal}; } Tex emissive_color() const { return {v->glow}; } Tex custom() const { return {v->extra}; } Tex ambient_occlusion() const { return {v->shade}; } };
  struct S { Values *v; void set_base_color(half3 c) { v->oBase = c; } void set_emissive_color(half3 c) { v->oGlow = c; } void set_normal(float3 n) { v->oNormal = n; } void set_roughness(half r) { v->oRough = r; } void set_metallic(half r) { v->oMetal = r; } void set_ambient_occlusion(half r) { v->oAO = r; } void set_specular(half r) { v->oSpec = r; } void set_opacity(half r) { v->oAlpha = r; } };
  struct C { Values *v; float roughness_scale() const { return v->roughScale; } float metallic_scale() const { return v->metalScale; } }; C material_constants() const { return {v}; }
  U uniforms() const { return {v}; } G geometry() const { return {v}; } T textures() const { return {v}; } S surface() { return {v}; } };
struct geometry_parameters { Values *v; struct G : surface_parameters::G { void set_world_position_offset(float3 o) { v->offset = o; } void set_model_position_offset(float3 o) { v->offset = o; } void set_normal(float3 n) { v->normal = n; } }; surface_parameters::U uniforms() const { return {v}; } G geometry() { return {{v}}; } };
}
