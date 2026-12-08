shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// 大地表：9 张实拍废土泥土贴图（贴图数组），按大尺度噪声分区 + 地图区域倾向自适应选层
// 层序：0 干裂废土 1 湿暗泥沼 2 污染泥沼 3 焦黑泥土 4 泥泞战区
//       5 辐射泥土 6 冻土 7 腐殖泥土 8 工业废土

uniform sampler2DArray dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float main_scale = 0.058;    // 细层每米 uv（约 17m 一个循环，近景看颗粒）
uniform float coarse_scale = 0.0105; // 粗层每米 uv（约 95m 一个循环，远景压重复）
uniform float detail_scale = 0.50;   // 细节层每米 uv（约 2m 一个循环）
uniform float cam_dist = 90.0;       // 相机距离，驱动细/粗层配比
uniform vec3 tint : source_color = vec3(0.95, 0.99, 1.03);
uniform float zone = 0.42;           // 区域倾向：0 荒废自然 → 1 工业焦土
uniform float wetness = 0.0;         // 湿滑度（水边/低洼更湿）
uniform float brightness = 1.16;     // 实拍贴图偏暗，抬一档
uniform float desat = 0.60;          // 去饱和（实拍偏艳，压成灰褐废土色）
uniform float normal_strength = 1.10;// 法线扰动强度
uniform float blend_noise = 0.0;     // 分区随机偏移，不同地图不一样
uniform float layer_bias = 0.0;      // 层偏移：绿地往腐殖土推，工业往废土推
uniform float veg = 0.0;             // 植被覆盖：0 裸土 → 1 荒地草皮（绿地专用，土上长草而不是刷绿漆）
uniform vec3 veg_col : source_color = vec3(0.30, 0.38, 0.16);
// 冬雪覆盖：0 原样 → 1 全城压成灰白（《无感染区》那种冬季航拍调子）
uniform float snow = 0.0;
uniform vec3 snow_col : source_color = vec3(0.76, 0.79, 0.83);

varying vec3 wpos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	return 0.62 * vnoise(p) + 0.26 * vnoise(p * 2.13) + 0.12 * vnoise(p * 4.31);
}

// 湿重（1/2 层是泥沼，表面更湿更反光）
float layer_is_wet(float l) {
	if (l < 0.5) return 0.0;          // 0 干裂
	if (l < 1.5) return 1.0;          // 1 湿暗
	if (l < 2.5) return 0.80;         // 2 污染
	return 0.10;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz;
	vec2 jit = vec2(blend_noise * 37.0, blend_noise * 11.0);

	// 低频扭曲：把规整的贴图网格掰弯，肉眼看不出平铺重复
	vec2 warp = vec2(fbm2(uv * 0.0026 + jit), fbm2(uv * 0.0026 + vec2(17.0, 9.0) + jit)) - 0.5;
	vec2 uvw = uv + warp * 30.0;

	// 宏观分区：低频 fbm 做局部扰动，主土质由这片地块的构成决定
	float sel = fbm2(uvw * 0.0016 + vec2(blend_noise * 5.0));
	float patch = vnoise(uvw * 0.0085 + 41.0);
	// 按地块类型选主土质：绿地多 → 腐殖土，普通城区 → 干裂废土，工业多 → 焦黑 + 工业废土
	float base_layer = 0.0;
	if (zone < 0.18) {
		base_layer = 7.0;               // 腐殖泥土
	} else if (zone < 0.60) {
		base_layer = 0.0;               // 寻常干裂废土
	} else {
		base_layer = 3.0;               // 焦黑泥土
	}
	float li = base_layer + (patch - 0.5) * 3.4 + (sel - 0.5) * 2.2;
	// 湿区把土质往湿暗泥沼推
	li = mix(li, 1.0, wetness * 0.55);
	li = clamp(li + layer_bias, 0.0, 8.0);
	float la = floor(li);
	float lb = min(la + 1.0, 8.0);
	float lf = smoothstep(0.20, 0.80, li - la);

	// 细层 + 粗层：近景用细层保颗粒，远景换成 57m 大循环，平铺感消失
	float lod = smoothstep(40.0, 140.0, cam_dist);
	vec2 uvF = uvw * main_scale;
	vec2 uvC = uvw * coarse_scale;
	// 手机带宽瓶颈：原来一次 4 张（细两层 + 粗两层），现在细层保留两层过渡、粗层只取一张
	vec3 fA = texture(dirt_tex, vec3(uvF, la)).rgb;
	vec3 fB = texture(dirt_tex, vec3(uvF, lb)).rgb;
	vec3 cA = texture(dirt_tex, vec3(uvC, la)).rgb;
	vec3 col = mix(mix(fA, fB, lf), cA, lod);

	// 细节层：高频颗粒压到主层上，近看不再是糊成一片的色块
	vec3 det = texture(dirt_tex, vec3(uvw * detail_scale + jit * 2.0, la)).rgb;
	float dg = dot(det, vec3(0.33, 0.36, 0.31));
	col *= 0.86 + 0.40 * dg;

	// 宏观明暗 + 色偏：几十米的慢变化，把平铺网格彻底打散（远景尤其明显）
	float mac = fbm2(uvw * 0.0185 + jit * 0.7);
	float mac2 = fbm2(uvw * 0.0061 + vec2(53.0, 29.0));
	col *= 0.74 + 0.54 * mac;
	col = mix(col, col * vec3(1.10, 0.98, 0.88), mac2 * 0.55);
	// 细碎的碎石/干草点：肉眼在 5-20m 处能看出的杂点，破掉"整块塑料布"的均质感
	float spot = smoothstep(0.70, 0.99, vnoise(uvw * 0.62 + 13.0));
	col = mix(col, col * 1.55 + vec3(0.030, 0.028, 0.022), spot * 0.45);

	// 植被：土上长草的斑块（深绿不匀、带枯黄、边缘破碎），不是一整块绿漆
	if (veg > 0.001) {
		float gmask = smoothstep(0.30, 0.78, fbm2(uvw * 0.045 + 9.0));
		float gmask2 = smoothstep(0.42, 0.92, vnoise(uvw * 0.19 + 3.0));
		float gh = 0.42 + 0.30 * vnoise(uvw * 0.34 + 5.0);
		vec3 gc = mix(veg_col, vec3(0.34, 0.33, 0.17), gmask2 * 0.55);   // 掺枯黄草
		gc *= 0.72 + 0.62 * gh;
		float gv = veg * clamp(gmask * 0.85 + gmask2 * 0.45, 0.0, 1.0);
		col = mix(col, gc, clamp(gv, 0.0, 0.92));
	}

	// 灰烬斑块：大尺度压一层灰，让废墟区有明暗节奏
	float ash = smoothstep(0.64, 0.94, vnoise(uvw * 0.016 + 77.0));
	col = mix(col, col * vec3(0.82, 0.81, 0.80) + vec3(0.020), ash * 0.30);

	// 去饱和：实拍土太艳，压回灰褐废土色
	float lum = dot(col, vec3(0.30, 0.56, 0.14));
	col = mix(vec3(lum), col, 1.0 - desat * 0.55);

	// 冬雪：整片压成灰白，用贴图明暗保颗粒，暗处露出车辙/裸土
	if (snow > 0.001) {
		float sl = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 sc = snow_col * (0.78 + 0.38 * sl);
		sc = mix(sc, vec3(0.44, 0.46, 0.49) * (0.72 + 0.45 * sl), smoothstep(0.55, 0.18, sl));
		// 雪面自身的高低起伏：低频噪声做灰阶差，免得整片像一张白纸
		sc *= 0.90 + 0.16 * mac;
		col = mix(col, sc, clamp(snow, 0.0, 1.0));
	}

	// 微法线：只用屏幕空间梯度 + 一次采样近似，省掉两次额外贴图读取（手机上是纯带宽浪费）
	vec2 duv = uvw * detail_scale;
	float h1 = dot(texture(dirt_tex, vec3(duv + vec2(0.018, 0.0), la)).rgb, vec3(0.33, 0.36, 0.31));
	float h2 = dg * 0.94 + 0.06 * h1;
	vec3 n = normalize(vec3((dg - h1) * normal_strength, 1.0, (dg - h2) * normal_strength * 2.0));
	NORMAL = normalize(mix(NORMAL, normalize(NORMAL + n * 0.6), 0.55));

	// 湿的地方更暗一点、更光滑（水渍反光）
	float w = layer_is_wet(la) * (1.0 - lf) + layer_is_wet(lb) * lf;
	w = max(w, wetness);
	ALBEDO = col * tint * brightness * mix(1.0, 0.86, w);
	ROUGHNESS = mix(0.96, 0.55, w * 0.85);
	SPECULAR = mix(0.15, 0.50, w);
}
