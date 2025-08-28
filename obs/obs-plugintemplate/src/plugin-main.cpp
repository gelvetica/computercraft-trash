/*
obs-websocket
Copyright (C) 2020-2021 Kyle Manning <tt2468@gmail.com>

This program is free software; you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation; either version 2 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License along
with this program. If not, see <https://www.gnu.org/licenses/>
*/

// Similar example code can be found in ../../src/obs-websocket.cpp
// You can test that sample code by specifying -DPLUGIN_TESTS=TRUE

#include <obs-module.h>
#include <obs-frontend-api.h>

#include "obs-websocket-api.h"
#include "sanjuuni.hpp"
WorkQueue work;
#include <opencv2/opencv.hpp>


// bs start
#include <QBuffer>
#include <QImageWriter>
#include <QFileInfo>
#include <QImage>
#include <QDir>
// bs end

OBS_DECLARE_MODULE()
OBS_MODULE_USE_DEFAULT_LOCALE(PLUGIN_NAME, "en-US")

obs_websocket_vendor vendor;

bool obs_module_load(void)
{
	blog(LOG_INFO, "Example obs-websocket-api plugin loaded!");
	return true;
}

void example_request_cb(obs_data_t *request_data, obs_data_t *response_data, void *priv_data);
void obs_module_post_load(void)
{
	vendor = obs_websocket_register_vendor("api_example_plugin");
	if (!vendor) {
		blog(LOG_ERROR, "Vendor registration failed! (obs-websocket should have logged something if installed properly.)");
		return;
	}

	if (!obs_websocket_vendor_register_request(vendor, "example_request", example_request_cb, NULL))
		blog(LOG_ERROR, "Failed to register `example_request` request with obs-websocket.");

	uint api_version = obs_websocket_get_api_version();
	if (api_version == 0) {
		blog(LOG_ERROR, "Unable to fetch obs-websocket plugin API version.");
		return;
	} else if (api_version == 1) {
		blog(LOG_WARNING, "Unsupported obs-websocket plugin API version for calling requests.");
		return;
	}

	struct obs_websocket_request_response *response = obs_websocket_call_request("GetVersion", NULL);
	if (!response) {
		blog(LOG_ERROR, "Failed to call GetVersion due to obs-websocket not being installed.");
		return;
	}
	blog(LOG_INFO, "[obs_module_post_load] Called GetVersion. Status Code: %u | Comment: %s | Response Data: %s",
	     response->status_code, response->comment, response->response_data);
	obs_websocket_request_response_free(response);
}

void obs_module_unload(void)
{
	blog(LOG_INFO, "Example obs-websocket-api plugin unloaded!");
}

Mat cvMatToCustomMat(const cv::Mat& cvImage) {
    // Ensure the cv::Mat has 3 channels and is of type CV_8UC3
    // CV_Assert(cvImage.type() == CV_8UC4);

    // Check if the input image is empty
    if (cvImage.empty()) {
        std::cerr << "Error: Input cv::Mat is empty!" << std::endl;
        return Mat(); // Return an empty custom Mat
    }

    // Initialize the custom Mat with correct dimensions using the constructor
    Mat customImage(cvImage.cols, cvImage.rows, uchar3{0, 0, 0}); // Default uchar3

    // Copy data from cv::Mat to custom Mat
    for (int row = 0; row < cvImage.rows; ++row) {
        for (int col = 0; col < cvImage.cols; ++col) {
            const cv::Vec3b& pixel = cvImage.at<cv::Vec3b>(row, col);
			uchar* sorry = (uchar*) customImage.vec.data() + 3*(row*cvImage.cols + col);
			sorry[0] = pixel[0];
			sorry[1] = pixel[1];
			sorry[2] = pixel[2];
        }
    }

    return customImage;
}

cv::Mat QImageToCvMat(const QImage& image) {
    // Ensure the QImage is in the correct format (RGBA8888)
    QImage converted = image.convertToFormat(QImage::Format_RGBA8888);

    // Create a cv::Mat using the QImage data
    cv::Mat mat(converted.height(), converted.width(), CV_8UC4, 
                const_cast<uchar*>(converted.bits()), 
                static_cast<size_t>(converted.bytesPerLine()));

    // Copy the data to ensure the cv::Mat is independent of the QImage
    return mat.clone();
}

QImage TakeSourceScreenshot(obs_source_t *source, bool &success, uint32_t requestedWidth = 0, uint32_t requestedHeight = 0)
{
	// Get info about the requested source
	const uint32_t sourceWidth = obs_source_get_width(source);
	const uint32_t sourceHeight = obs_source_get_height(source);
	const double sourceAspectRatio = ((double)sourceWidth / (double)sourceHeight);

	uint32_t imgWidth = sourceWidth;
	uint32_t imgHeight = sourceHeight;

	// Determine suitable image width
	if (requestedWidth) {
		imgWidth = requestedWidth;

		if (!requestedHeight)
			imgHeight = ((double)imgWidth / sourceAspectRatio);
	}

	// Determine suitable image height
	if (requestedHeight) {
		imgHeight = requestedHeight;

		if (!requestedWidth)
			imgWidth = ((double)imgHeight * sourceAspectRatio);
	}

	// Create final image texture
	QImage ret(imgWidth, imgHeight, QImage::Format::Format_RGBA8888);
	ret.fill(0);

	// Video image buffer
	uint8_t *videoData = nullptr;
	uint32_t videoLinesize = 0;

	// Enter graphics context
	obs_enter_graphics();

	gs_texrender_t *texRender = gs_texrender_create(GS_RGBA, GS_ZS_NONE);
	gs_stagesurf_t *stageSurface = gs_stagesurface_create(imgWidth, imgHeight, GS_RGBA);

	success = false;
	gs_texrender_reset(texRender);
	if (gs_texrender_begin(texRender, imgWidth, imgHeight)) {
		vec4 background;
		vec4_zero(&background);

		gs_clear(GS_CLEAR_COLOR, &background, 0.0f, 0);
		gs_ortho(0.0f, (float)sourceWidth, 0.0f, (float)sourceHeight, -100.0f, 100.0f);

		gs_blend_state_push();
		gs_blend_function(GS_BLEND_ONE, GS_BLEND_ZERO);

		obs_source_inc_showing(source);
		obs_source_video_render(source);
		obs_source_dec_showing(source);

		gs_blend_state_pop();
		gs_texrender_end(texRender);

		gs_stage_texture(stageSurface, gs_texrender_get_texture(texRender));
		if (gs_stagesurface_map(stageSurface, &videoData, &videoLinesize)) {
			int lineSize = ret.bytesPerLine();
			for (uint y = 0; y < imgHeight; y++) {
				memcpy(ret.scanLine(y), videoData + (y * videoLinesize), lineSize);
			}
			gs_stagesurface_unmap(stageSurface);
			success = true;
		}
	}

	gs_stagesurface_destroy(stageSurface);
	gs_texrender_destroy(texRender);

	obs_leave_graphics();

	return ret;
}



void example_request_cb(obs_data_t *request_data, obs_data_t *response_data, void *priv_data)
{
	blog(LOG_INFO, "got here");
	

	uint32_t requestedWidth{0};
	uint32_t requestedHeight{0};

	requestedWidth = obs_data_get_int(request_data, "imageWidth");
	requestedHeight = obs_data_get_int(request_data, "imageHeight");
	
	bool success;
	QImage qimg = TakeSourceScreenshot(obs_frontend_get_current_scene(), success, requestedWidth, requestedHeight);

	if (success) {obs_data_set_bool(response_data, "did_it", true);};
	cv::Mat mi = QImageToCvMat(qimg);
	cv::cvtColor(mi, mi, cv::COLOR_RGBA2BGR);
	//cv::imshow("asd", mi);
	Mat cmat = cvMatToCustomMat(mi);
	//com
	uchar *characters, *colors;
	// Mat cmat = makeLabImage(bmat, NULL);
	std::vector<Vec3b> palette = reducePalette_kMeans(cmat, 16);
	blog(LOG_INFO, "1");
	Mat out2 = ditherImage(cmat, palette, NULL);
	Mat1b pimg = rgbToPaletteImage(out2, palette, NULL);
	blog(LOG_INFO, "2");
	makeCCImage(pimg, palette, &characters, &colors, NULL);
	blog(LOG_INFO, "3");
	std::string out = makeTable(characters, colors, palette, pimg.width / 2, pimg.height / 3, false, true, false);
	out = "{" + out + "}";
	blog(LOG_INFO, "4");
	//com end
	const char *cstr = out.c_str();
	obs_data_set_string(response_data, "bimg", cstr);
	UNUSED_PARAMETER(priv_data);
}
