shader_type canvas_item;

varying vec4 v_vertex_color;

void vertex() {
	v_vertex_color = COLOR;
}

vec4 sample_bilinear_clamped(sampler2D tex, vec2 sample_px, ivec2 itex_size, vec2 tex_size) {
	vec2 clamped_px = clamp(sample_px, vec2(0.5), tex_size - vec2(0.5));
	vec2 p = clamped_px - vec2(0.5);
	ivec2 i0 = max(ivec2(floor(p)), ivec2(0));
	ivec2 i1 = min(i0 + ivec2(1), itex_size - ivec2(1));
	vec2 f = fract(p);

	vec4 c00 = texelFetch(tex, i0, 0);
	vec4 c10 = texelFetch(tex, ivec2(i1.x, i0.y), 0);
	vec4 c01 = texelFetch(tex, ivec2(i0.x, i1.y), 0);
	vec4 c11 = texelFetch(tex, i1, 0);

	float w00 = (1.0 - f.x) * (1.0 - f.y);
	float w10 = f.x * (1.0 - f.y);
	float w01 = (1.0 - f.x) * f.y;
	float w11 = f.x * f.y;

	float a00 = c00.a * w00;
	float a10 = c10.a * w10;
	float a01 = c01.a * w01;
	float a11 = c11.a * w11;
	float alpha = a00 + a10 + a01 + a11;

	vec3 rgb = alpha > 1e-5
		? (c00.rgb * a00 + c10.rgb * a10 + c01.rgb * a01 + c11.rgb * a11) / alpha
		: vec3(0.0);

	return vec4(rgb, alpha);
}

vec4 sample_rgss_tap(sampler2D tex, vec2 sample_px, ivec2 itex_size, vec2 tex_size) {
	if (sample_px.x < 0.0 || sample_px.y < 0.0 || sample_px.x >= tex_size.x || sample_px.y >= tex_size.y) {
		return vec4(0.0);
	}
	return sample_bilinear_clamped(tex, sample_px, itex_size, tex_size);
}

void fragment() {
	ivec2 itex_size = textureSize(TEXTURE, 0);
	vec2 tex_size = vec2(itex_size);
	vec2 px = UV * tex_size;
	vec2 dpx_dx = dFdx(px);
	vec2 dpx_dy = dFdy(px);
	vec2 px_delta_raw = fwidth(px);

	if (max(px_delta_raw.x, px_delta_raw.y) > 1.05) {
		vec4 s0 = sample_rgss_tap(TEXTURE, px + dpx_dx * -0.375 + dpx_dy * -0.125, itex_size, tex_size);
		vec4 s1 = sample_rgss_tap(TEXTURE, px + dpx_dx *  0.125 + dpx_dy * -0.375, itex_size, tex_size);
		vec4 s2 = sample_rgss_tap(TEXTURE, px + dpx_dx *  0.375 + dpx_dy *  0.125, itex_size, tex_size);
		vec4 s3 = sample_rgss_tap(TEXTURE, px + dpx_dx * -0.125 + dpx_dy *  0.375, itex_size, tex_size);

		vec3 premul_rgb = s0.rgb * s0.a + s1.rgb * s1.a + s2.rgb * s2.a + s3.rgb * s3.a;
		float alpha = (s0.a + s1.a + s2.a + s3.a) * 0.25;
		vec3 rgb = alpha > 1e-5 ? (premul_rgb * 0.25) / alpha : vec3(0.0);
		COLOR = vec4(rgb, alpha) * v_vertex_color;
	} else {
		vec2 px_delta = clamp(px_delta_raw, vec2(1e-4), vec2(1.0));
		vec2 seam = floor(px + 0.5);
		vec2 aa_px = seam + clamp((px - seam) / px_delta, -0.5, 0.5);
		COLOR = sample_bilinear_clamped(TEXTURE, aa_px, itex_size, tex_size) * v_vertex_color;
	}
}
