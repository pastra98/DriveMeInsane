shader_type canvas_item;

varying vec4 v_vertex_color;

void vertex() {
	v_vertex_color = COLOR;
}

void fragment() {
	ivec2 itex_size = textureSize(TEXTURE, 0);
	vec2 tex_size = vec2(itex_size);
	vec2 px = UV * tex_size;
	vec2 px_delta = clamp(fwidth(px), vec2(1e-4), vec2(1.0));
	vec2 seam = floor(px + 0.5);
	vec2 aa_px = seam + clamp((px - seam) / px_delta, -0.5, 0.5);

	vec2 clamped_px = clamp(aa_px, vec2(0.5), tex_size - vec2(0.5));
	vec2 p = clamped_px - vec2(0.5);
	ivec2 i0 = max(ivec2(floor(p)), ivec2(0));
	ivec2 i1 = min(i0 + ivec2(1), itex_size - ivec2(1));
	vec2 f = fract(p);

	vec4 c00 = texelFetch(TEXTURE, i0, 0);
	vec4 c10 = texelFetch(TEXTURE, ivec2(i1.x, i0.y), 0);
	vec4 c01 = texelFetch(TEXTURE, ivec2(i0.x, i1.y), 0);
	vec4 c11 = texelFetch(TEXTURE, i1, 0);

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

	COLOR = vec4(rgb, alpha) * v_vertex_color;
}
