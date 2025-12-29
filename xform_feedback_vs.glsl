#version 440            
layout(location = 0) uniform mat4 M;
layout(location = 1) uniform float time;
layout(location = 2) uniform float pointsize;
layout(location = 3) uniform float delta_time;

layout(std140, binding = 0) uniform SceneUniforms
{
   mat4 PV;	//camera projection * view matrix
   vec4 eye_w;	//world-space eye position
};

layout(location = 0) in vec3 pos_attrib;
layout(location = 1) in vec3 vel_attrib;
layout(location = 2) in float age_attrib;

//write into the first bound tfo
layout(xfb_buffer = 0) out;

//interleave attrib order was pos, vel, age
//3 floats + 3 floats + 1 float = 7 floats -> stride = 7*sizeof(float) = 28 bytes

//pos offset = 0 bytes
layout(xfb_offset = 0, xfb_stride = 28) out vec3 pos_out; 

//vel offset = 3*sizeof(float) = 12 bytes
layout(xfb_offset = 12, xfb_stride = 28) out vec3 vel_out; 

//age offset = 6*sizeof(float) = 24 bytes
layout(xfb_offset = 24, xfb_stride = 28) out float age_out;

//Basic velocity field
vec3 velocity(vec3 p);

//pseudorandom number
vec3 hash( vec3 f );

const float gravity = 9.81;  // Gravitational acceleration
const float ground_y_coordinate = -1.0; // Y-coordinate of the ground plane
const float coefficient_of_restitution = 0.8; // Coefficient of restitution for collision reaction

// Function to simulate particle movement
vec3 simulateParticle(vec3 position, vec3 velocity, float deltaTime) {
	// Apply gravity
	velocity.y -= gravity * deltaTime;

	// Check for collision with ground plane
	if (position.y < ground_y_coordinate) {
		// Perform collision reaction
		velocity.y *= -coefficient_of_restitution;
		position.y = ground_y_coordinate; // Ensure the particle stays above or on the ground
	}

	// Update position based on velocity
	position += velocity * deltaTime;

	return position;
}


void main(void)
{
	//Draw current particles from vbo


	
	gl_Position = PV*M*vec4(pos_attrib, 1.0);
	gl_PointSize = pointsize*sin(age_attrib);

	//Compute particle attributes for next frame
	vel_out = velocity(pos_attrib);
	pos_out = pos_attrib + 0.003*vel_out.xyz;
	age_out = age_attrib - 1.0; //decrement age each frame

	vec3 newPosition = simulateParticle(pos_out, vel_out, delta_time);
	gl_Position = vec4(newPosition,1) * PV * M * vec4(pos_attrib, 1.0);
	//Reinitialize particles as needed with pseudorandom position and age
	//if(age_out <= 0.0 || length(pos_out) > 2.5f)
	//{
	//	
	//	vec3 seed = vec3(float(gl_VertexID), time/10.0, gl_Position.x); //seed for the random number generator
	//	vec3 rand = hash(seed);
	//	pos_out = vec3(2.0*rand.xy-vec2(1.0), -2.0).xzy;

	//	age_out = 500.0 + 1000.0*dot(rand,vec3(0.333));
	//}
	if (age_out <= 0.0 || length(pos_out - pos_attrib) > 2.5f)
	{
		// Reinitialize only if the particle has expired or moved too far from its initial position

		// Use gl_VertexID to initialize each particle at a different location
		vec3 seed = vec3(float(gl_VertexID), time / 10.0, gl_Position.x); // Seed for the random number generator
		vec3 rand = hash(seed);

		// Randomize the position within a smaller range around the initial position
		vec3 newPos = pos_attrib + 0.5 * (2.0 * rand.xy - vec2(1.0),1.0);

		// Ensure the particle stays above or on the ground
		newPos.y = max(newPos.y, ground_y_coordinate);

		// Assign the new position
		pos_out = newPos;

		// Randomize the age within a certain range
		age_out = 500.0 + 1000.0 * dot(rand, vec3(0.333));
	}

	

}


vec3 v0(vec3 p)
{
	return vec3(sin(p.y*5.0), -sin(p.x*7.0), +cos(1.2*p.z));
}

vec3 v(vec3 p)
{
	vec3 t = vec3(0.0, 0.5*time, 0.0);
	return v0(p.xyz-t) + v0(p.yxz+t);
} 

vec3 velocity(vec3 p) //fractal sum of basic vector field
{
	const int n = 5;
	vec3 octaves = vec3(0.0);
	float scale = 1.5;
	for(int i=0; i<n; i++)
	{
		octaves = octaves + v(scale*p)/scale;
		scale*= 1.5;
	}
	return 0.5*octaves.xzy;
}


////////////////////////////////////////////////////////////
//Pseudorandom number generation

const uint k_hash = 1103515245U;  // GLIB C

vec3 uhash3( uvec3 x )  
{
    x = ((x>>8U)^x.yzx)*k_hash;
    x = ((x>>8U)^x.yzx)*k_hash;
    x = ((x>>8U)^x.yzx)*k_hash;
    
    return vec3(x)/float(0xffffffffU);
}

vec3 hash( vec3 f )
{ 
    return uhash3( uvec3( floatBitsToUint(f.x),
                          floatBitsToUint(f.y),
                          floatBitsToUint(f.z) ) );
}