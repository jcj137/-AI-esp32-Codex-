import argparse
import sys
import time

import paho.mqtt.client as mqtt


VALID_STATES = ("idle", "thinking", "happy", "sad", "speaking", "error")


def parse_args():
    parser = argparse.ArgumentParser(
        description="Send a desktop buddy state to ESP32 over MQTT."
    )
    parser.add_argument(
        "state",
        choices=VALID_STATES,
        help="State to send to the ESP32 screen.",
    )
    parser.add_argument(
        "--host",
        required=True,
        help="MQTT broker IP address or host name.",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=1883,
        help="MQTT broker port. Default: 1883.",
    )
    parser.add_argument(
        "--topic",
        default="buddy/state",
        help="MQTT topic. Default: buddy/state.",
    )
    parser.add_argument(
        "--user",
        default="",
        help="MQTT username, if your broker needs one.",
    )
    parser.add_argument(
        "--password",
        default="",
        help="MQTT password, if your broker needs one.",
    )
    return parser.parse_args()


def main():
    args = parse_args()

    try:
        client = mqtt.Client(
            mqtt.CallbackAPIVersion.VERSION2,
            client_id="buddy-state-sender",
        )
    except AttributeError:
        client = mqtt.Client(client_id="buddy-state-sender")

    if args.user:
        client.username_pw_set(args.user, args.password)

    try:
        print(f"Connecting MQTT {args.host}:{args.port} ...")
        client.connect(args.host, args.port, keepalive=30)
        client.loop_start()
        time.sleep(0.2)

        result = client.publish(args.topic, args.state, qos=0, retain=False)
        result.wait_for_publish()

        if result.rc != mqtt.MQTT_ERR_SUCCESS:
            print(f"Publish failed, rc={result.rc}")
            return 1

        print(f"Sent state '{args.state}' to topic '{args.topic}'")
        return 0
    except Exception as exc:
        print(f"MQTT send failed: {exc}")
        return 1
    finally:
        client.loop_stop()
        client.disconnect()


if __name__ == "__main__":
    sys.exit(main())
