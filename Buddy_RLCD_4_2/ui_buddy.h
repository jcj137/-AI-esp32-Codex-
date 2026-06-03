#pragma once

#include <Arduino.h>
#include <lvgl.h>

void Buddy_Create();
void Buddy_SetConnectionStatus(bool wifi_connected, bool mqtt_connected, const char *ip_address);
void Buddy_NextMood();
bool Buddy_SetExpression(const char *expr);
const char *Buddy_CurrentExpression();
