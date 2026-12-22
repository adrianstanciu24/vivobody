#!/usr/bin/env python3
#
#  verify_scenario.py
#  vivobody
#
#  Drives deterministic Baguette verification scenarios from declarative JSON.
#  Elements are selected through accessibility semantics and tapped at the
#  visible midpoint of their reported frame, so flows never depend on recorded
#  screen coordinates. Every run leaves a screenshot, UI tree, action trace,
#  runtime log, and machine-readable result in its scenario artifact folder.
#

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import time
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Callable, Iterable, Mapping, Sequence


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SCENARIOS_DIR = ROOT / "Scripts" / "verify_scenarios"
DEFAULT_TIMEOUT = 15.0
POLL_INTERVAL = 0.25
# A hung simctl or Baguette call must fail the scenario instead of blocking it.
COMMAND_TIMEOUT = 120.0
DESCRIBE_TIMEOUT = 30.0
# iOS asks before an app opened through `simctl openurl` takes the URL.
OPEN_CONFIRMATION_LABEL = re.compile(r"^Open in “.+”\?$")

EXACT_SELECTOR_FIELDS = ("identifier", "label", "role", "value")
TEXT_SELECTOR_FIELDS = ("identifier", "label", "value")
SUPPORTED_SELECTOR_FIELDS = {
    *EXACT_SELECTOR_FIELDS,
    *(f"{field}Contains" for field in TEXT_SELECTOR_FIELDS),
    *(f"{field}Regex" for field in TEXT_SELECTOR_FIELDS),
    "enabled",
    "visible",
}
INTERFACE_ROTATIONS = ("counterclockwise",)


class ScenarioFailure(RuntimeError):
    """Expected scenario failure with a concise, actionable diagnostic."""


@dataclass(frozen=True)
class Match:
    node: Mapping[str, Any]
    path: str


def _number(value: Any) -> float | None:
    if isinstance(value, (int, float)) and not isinstance(value, bool):
        return float(value)
    return None


def node_frame(node: Mapping[str, Any]) -> tuple[float, float, float, float] | None:
    frame = node.get("frame")
    if not isinstance(frame, Mapping):
        return None
    values = tuple(_number(frame.get(key)) for key in ("x", "y", "width", "height"))
    if any(value is None for value in values):
        return None
    x, y, width, height = values
    assert x is not None and y is not None and width is not None and height is not None
    return x, y, width, height


def visible_intersection(
    node: Mapping[str, Any],
    root: Mapping[str, Any],
) -> tuple[float, float, float, float] | None:
    if node.get("hidden") is True:
        return None
    frame = node_frame(node)
    root_frame = node_frame(root)
    if frame is None or root_frame is None:
        return None
    x, y, width, height = frame
    root_x, root_y, root_width, root_height = root_frame
    if width <= 0 or height <= 0 or root_width <= 0 or root_height <= 0:
        return None
    left = max(x, root_x)
    top = max(y, root_y)
    right = min(x + width, root_x + root_width)
    bottom = min(y + height, root_y + root_height)
    if right <= left or bottom <= top:
        return None
    return left, top, right - left, bottom - top


def element_midpoint(
    node: Mapping[str, Any],
    root: Mapping[str, Any],
) -> tuple[float, float]:
    return element_point(node, root, 0.5, 0.5)


def element_point(
    node: Mapping[str, Any],
    root: Mapping[str, Any],
    x_fraction: float,
    y_fraction: float,
) -> tuple[float, float]:
    intersection = visible_intersection(node, root)
    if intersection is None:
        raise ScenarioFailure("Cannot tap an element without a visible on-screen frame.")
    x, y, width, height = intersection
    return x + width * x_fraction, y + height * y_fraction


def interface_tree(tree: Mapping[str, Any], rotation: str | None) -> Mapping[str, Any]:
    """Puts every frame of a sideways display in landscape interface points.

    On a display whose interface runs sideways in the framebuffer, such as the
    iPhone Duo open display, Baguette reports the root frame and the child
    frames in different spaces. Which one is which depends on the runtime.
    """
    frame = node_frame(tree)
    if rotation is None or frame is None:
        return tree
    _, _, width, height = frame
    if width <= height:
        # Root in portrait framebuffer points, children already in interface points.
        return {**tree, "frame": {"x": 0.0, "y": 0.0, "width": height, "height": width}}
    # Newer simulator runtimes report the reverse: the root in landscape
    # interface points and every child in portrait framebuffer points.
    children = tree.get("children")
    rotated = [
        _interface_frames(child, width) if isinstance(child, Mapping) else child
        for child in (children if isinstance(children, list) else [])
    ]
    return {
        **tree,
        "frame": {"x": 0.0, "y": 0.0, "width": width, "height": height},
        "children": rotated,
    }


def _interface_frames(node: Mapping[str, Any], interface_width: float) -> Mapping[str, Any]:
    """Rotates a subtree's framebuffer frames into landscape interface points."""
    rotated = dict(node)
    frame = node_frame(node)
    if frame is not None:
        x, y, width, height = frame
        rotated["frame"] = {
            "x": interface_width - (y + height),
            "y": x,
            "width": height,
            "height": width,
        }
    children = node.get("children")
    if isinstance(children, list):
        rotated["children"] = [
            _interface_frames(child, interface_width) if isinstance(child, Mapping) else child
            for child in children
        ]
    return rotated


def framebuffer_size(root: Mapping[str, Any], rotation: str | None) -> tuple[float, float]:
    frame = node_frame(root)
    if frame is None:
        raise ScenarioFailure("Application accessibility root has no usable frame.")
    _, _, width, height = frame
    if rotation is None:
        return width, height
    return height, width


def framebuffer_point(
    root: Mapping[str, Any],
    rotation: str | None,
    x: float,
    y: float,
) -> tuple[float, float]:
    """Converts an interface point into the framebuffer point Baguette taps."""
    if rotation is None:
        return x, y
    frame = node_frame(root)
    if frame is None:
        raise ScenarioFailure("Application accessibility root has no usable frame.")
    _, _, width, _ = frame
    return y, width - x


SWIPE_DIRECTIONS = {"up", "down", "left", "right"}
HORIZONTAL_SWIPE_DIRECTIONS = {"left", "right"}


def swipe_points(
    root: Mapping[str, Any],
    direction: str,
    lane: Mapping[str, Any] | None = None,
) -> tuple[float, float, float, float]:
    """Swipes down the center line of the lane element, or of the screen.

    Baguette reports a flat list of leaf elements, so a pane is named by any
    visible element in it. The vertical span always comes from the screen.
    A horizontal swipe ("left" moves content left, revealing what is to the
    right) runs along the lane's horizontal center line, so it scrolls a
    row such as a chip strip instead of the page.
    """
    root_frame = node_frame(root)
    if root_frame is None:
        raise ScenarioFailure("Application accessibility root has no usable frame.")
    x, y, width, height = root_frame
    if direction in HORIZONTAL_SWIPE_DIRECTIONS:
        if lane is None:
            raise ScenarioFailure("A left or right swipe needs a lane selector.")
        area = visible_intersection(lane, root)
        if area is None:
            raise ScenarioFailure("Swipe lane has no visible on-screen frame.")
        _, lane_y, _, lane_height = area
        center_y = lane_y + lane_height * 0.5
        if direction == "left":
            return x + width * 0.8, center_y, x + width * 0.3, center_y
        return x + width * 0.3, center_y, x + width * 0.8, center_y
    center_x = x + width * 0.5
    if lane is not None:
        area = visible_intersection(lane, root)
        if area is None:
            raise ScenarioFailure("Swipe lane has no visible on-screen frame.")
        lane_x, _, lane_width, _ = area
        center_x = lane_x + lane_width * 0.5
    if direction == "up":
        return center_x, y + height * 0.68, center_x, y + height * 0.32
    if direction == "down":
        return center_x, y + height * 0.32, center_x, y + height * 0.68
    raise ScenarioFailure("Swipe direction must be 'up', 'down', 'left', or 'right'.")


def swipe_lane(
    tree: Mapping[str, Any],
    selector: Mapping[str, Any] | None,
    direction: str = "up",
) -> Mapping[str, Any] | None:
    if selector is None:
        return None
    matches = find_matches(tree, selector)
    if len(matches) == 1:
        return matches[0].node
    # A horizontal swipe uses only the lane's row, and the elements of a
    # scrolling row come and go, so any visible match in the row will do.
    if matches and direction in HORIZONTAL_SWIPE_DIRECTIONS:
        return matches[0].node
    # The rows of one list share a center line, so any of them gives the
    # same vertical swipe.
    areas = [visible_intersection(match.node, tree) for match in matches]
    centers = [area[0] + area[2] * 0.5 for area in areas if area is not None]
    if centers and len(centers) == len(matches) and max(centers) - min(centers) <= 1:
        return matches[0].node
    rendered = json.dumps(selector, sort_keys=True)
    if not matches:
        raise ScenarioFailure(f"No visible swipe lane matched selector {rendered}.")
    candidates = "\n".join(f"  - {describe_node(match)}" for match in matches[:8])
    raise ScenarioFailure(
        f"Swipe lane {rendered} matched {len(matches)} visible elements; "
        f"lanes must be unique:\n{candidates}"
    )


def walk_nodes(node: Mapping[str, Any], path: str = "root") -> Iterable[Match]:
    yield Match(node=node, path=path)
    children = node.get("children", [])
    if not isinstance(children, list):
        return
    for index, child in enumerate(children):
        if isinstance(child, Mapping):
            yield from walk_nodes(child, f"{path}.children[{index}]")


def validate_selector(selector: Mapping[str, Any]) -> None:
    unknown = set(selector) - SUPPORTED_SELECTOR_FIELDS
    if unknown:
        names = ", ".join(sorted(unknown))
        raise ScenarioFailure(f"Unsupported selector field(s): {names}")
    if not selector or set(selector).issubset({"visible", "enabled"}):
        raise ScenarioFailure("A selector must include an identifier, label, role, or value matcher.")
    for key, value in selector.items():
        if key in {"visible", "enabled"}:
            if not isinstance(value, bool):
                raise ScenarioFailure(f"Selector field {key!r} must be a boolean.")
        elif not isinstance(value, str):
            raise ScenarioFailure(f"Selector field {key!r} must be a string.")
        elif key.endswith("Regex"):
            try:
                re.compile(value)
            except re.error as error:
                raise ScenarioFailure(f"Invalid regex in {key!r}: {error}") from error


def selector_matches(
    node: Mapping[str, Any],
    selector: Mapping[str, Any],
    root: Mapping[str, Any],
) -> bool:
    validate_selector(selector)
    visible = visible_intersection(node, root) is not None
    if selector.get("visible", True) != visible:
        return False
    if "enabled" in selector and node.get("enabled") is not selector["enabled"]:
        return False

    for field in EXACT_SELECTOR_FIELDS:
        if field in selector and node.get(field) != selector[field]:
            return False
    for field in TEXT_SELECTOR_FIELDS:
        actual = node.get(field)
        contains_key = f"{field}Contains"
        regex_key = f"{field}Regex"
        if contains_key in selector:
            if actual is None or selector[contains_key] not in str(actual):
                return False
        if regex_key in selector:
            if actual is None or re.search(selector[regex_key], str(actual)) is None:
                return False
    return True


def find_matches(
    tree: Mapping[str, Any],
    selector: Mapping[str, Any],
) -> list[Match]:
    return [
        match
        for match in walk_nodes(tree)
        if selector_matches(match.node, selector, tree)
    ]


def describe_node(match: Match) -> str:
    node = match.node
    fields = []
    for key in ("identifier", "label", "role", "value"):
        value = node.get(key)
        if value is not None:
            fields.append(f"{key}={value!r}")
    frame = node_frame(node)
    if frame is not None:
        fields.append(f"frame={frame}")
    return f"{match.path} ({', '.join(fields)})"


def choose_unique(matches: Sequence[Match], selector: Mapping[str, Any]) -> Match:
    if len(matches) == 1:
        return matches[0]
    rendered = json.dumps(selector, sort_keys=True)
    if not matches:
        raise ScenarioFailure(f"No visible element matched selector {rendered}.")
    candidates = "\n".join(f"  - {describe_node(match)}" for match in matches[:8])
    raise ScenarioFailure(
        f"Selector {rendered} matched {len(matches)} visible elements; taps must be unique:\n{candidates}"
    )


def constraint_failures(
    tree: Mapping[str, Any],
    required: Sequence[Mapping[str, Any]],
    forbidden: Sequence[Mapping[str, Any]],
) -> list[str]:
    failures: list[str] = []
    for selector in required:
        if not find_matches(tree, selector):
            failures.append(f"missing required {json.dumps(selector, sort_keys=True)}")
    for selector in forbidden:
        matches = find_matches(tree, selector)
        if matches:
            failures.append(
                f"found forbidden {json.dumps(selector, sort_keys=True)}: "
                f"{describe_node(matches[0])}"
            )
    return failures


def log_constraint_failures(
    source: str,
    required: Sequence[str],
    forbidden: Sequence[str],
) -> list[str]:
    failures = [f"missing required log {value!r}" for value in required if value not in source]
    failures.extend(
        f"found forbidden log {value!r}"
        for value in forbidden
        if value in source
    )
    return failures


class ScenarioRunner:
    def __init__(
        self,
        *,
        scenario: Mapping[str, Any],
        udid: str,
        bundle_id: str,
        output_dir: Path,
        baguette: str,
        timeout: float,
        quiet: bool = False,
    ) -> None:
        self.scenario = scenario
        self.udid = udid
        self.bundle_id = bundle_id
        self.output_dir = output_dir
        self.baguette = baguette
        self.timeout = timeout
        self.quiet = quiet
        self.open_confirmation_deadline = 0.0
        self.interface_rotation: str | None = scenario.get("interfaceRotation")
        self.current_tree_path = output_dir / "current-ui.json"
        self.actions_path = output_dir / "actions.log"
        self.runtime_path = output_dir / "runtime.log"
        self.runtime_process: subprocess.Popen[str] | None = None
        self.runtime_handle: Any = None
        self.started_at = datetime.now(timezone.utc)

    def log(self, message: str) -> None:
        timestamp = datetime.now(timezone.utc).isoformat(timespec="milliseconds")
        line = f"{timestamp}  {message}"
        if not self.quiet:
            print(line, flush=True)
        with self.actions_path.open("a", encoding="utf-8") as stream:
            stream.write(line + "\n")

    def command(self, arguments: Sequence[str], *, check: bool = True) -> subprocess.CompletedProcess[str]:
        self.log("$ " + " ".join(arguments))
        try:
            result = subprocess.run(
                list(arguments),
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                check=False,
                timeout=COMMAND_TIMEOUT,
            )
        except subprocess.TimeoutExpired as error:
            raise ScenarioFailure(
                f"Command timed out after {COMMAND_TIMEOUT:.0f}s: {' '.join(arguments)}"
            ) from error
        if result.stdout.strip():
            with self.actions_path.open("a", encoding="utf-8") as stream:
                stream.write(result.stdout.rstrip() + "\n")
        if check and result.returncode != 0:
            raise ScenarioFailure(
                f"Command failed with status {result.returncode}: {' '.join(arguments)}"
            )
        return result

    def start_runtime_log(self) -> None:
        self.runtime_handle = self.runtime_path.open("w", encoding="utf-8")
        self.runtime_process = subprocess.Popen(
            [
                "xcrun",
                "simctl",
                "spawn",
                self.udid,
                "log",
                "stream",
                "--style",
                "compact",
                "--level",
                "default",
                "--predicate",
                'process == "vivobody" AND '
                '(messageType == error OR messageType == fault OR '
                'subsystem BEGINSWITH "astanciu.vivobody")',
            ],
            text=True,
            stdout=self.runtime_handle,
            stderr=subprocess.STDOUT,
        )

    def stop_runtime_log(self) -> None:
        if self.runtime_process is not None:
            self.runtime_process.terminate()
            try:
                self.runtime_process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                self.runtime_process.kill()
                self.runtime_process.wait(timeout=3)
            self.runtime_process = None
        if self.runtime_handle is not None:
            self.runtime_handle.close()
            self.runtime_handle = None

    def open_hinge(self) -> None:
        """Unfolds the iPhone Duo, which boots closed on its cover display."""
        result = self.command(
            [
                self.baguette,
                "hinge",
                "--udid",
                self.udid,
                "--pose",
                "flat",
                "--duration",
                "0",
            ],
            check=False,
        )
        if result.returncode != 0:
            raise ScenarioFailure(
                "This scenario is written for the iPhone Duo open display. "
                "Run it with SIMULATOR_NAME='iPhone Duo'."
            )

    def launch_arguments(self, configuration: Mapping[str, Any]) -> list[str]:
        arguments: list[str] = []
        if configuration.get("reset", False):
            arguments.append("--ui-test-reset")
        tab = configuration.get("tab")
        if tab is not None:
            if tab not in {"today", "history", "library", "insights", "me"}:
                raise ScenarioFailure(f"Unknown launch tab {tab!r}.")
            arguments.extend(["--verify-tab", tab])
        extra = configuration.get("arguments", [])
        if not isinstance(extra, list) or not all(isinstance(value, str) for value in extra):
            raise ScenarioFailure("launch.arguments must be an array of strings.")
        arguments.extend(extra)
        return arguments

    def launch(self, configuration: Mapping[str, Any]) -> None:
        arguments = self.launch_arguments(configuration)
        self.command(
            ["xcrun", "simctl", "terminate", self.udid, self.bundle_id],
            check=False,
        )
        if configuration.get("resetPermissions", False):
            self.command([
                "xcrun", "simctl", "privacy", self.udid,
                "reset", "all", self.bundle_id,
            ])
        self.command(
            ["xcrun", "simctl", "launch", self.udid, self.bundle_id, *arguments]
        )
        self.wait_for_application()

    def describe_tree(self, output: Path | None = None) -> Mapping[str, Any]:
        destination = output or self.current_tree_path
        destination.unlink(missing_ok=True)
        try:
            result = subprocess.run(
                [
                    self.baguette,
                    "describe-ui",
                    "--udid",
                    self.udid,
                    "--output",
                    str(destination),
                ],
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                check=False,
                timeout=DESCRIBE_TIMEOUT,
            )
        except subprocess.TimeoutExpired as error:
            raise ScenarioFailure(
                f"Baguette did not describe the UI within {DESCRIBE_TIMEOUT:.0f}s."
            ) from error
        if result.returncode != 0 or not destination.exists():
            detail = result.stdout.strip() or "no accessibility tree produced"
            raise ScenarioFailure(f"Baguette could not describe the UI: {detail}")
        try:
            tree = json.loads(destination.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as error:
            raise ScenarioFailure(f"Invalid accessibility tree at {destination}: {error}") from error
        if not isinstance(tree, Mapping):
            raise ScenarioFailure("Accessibility tree root must be a JSON object.")
        tree = interface_tree(tree, self.interface_rotation)
        if (
            output is None
            and time.monotonic() < self.open_confirmation_deadline
            and self.accept_open_confirmation(tree)
        ):
            time.sleep(POLL_INTERVAL)
            return self.describe_tree()
        return tree

    def accept_open_confirmation(self, tree: Mapping[str, Any]) -> bool:
        """Taps Open on the system prompt that can follow `simctl openurl`.

        The prompt belongs to the system, not the app, so no scenario selector
        can reach it, and the URL is not delivered until it is answered.
        """
        prompts = [
            match
            for match in walk_nodes(tree)
            if match.node.get("role") == "AXStaticText"
            and OPEN_CONFIRMATION_LABEL.match(str(match.node.get("label") or ""))
        ]
        buttons = find_matches(tree, {"role": "AXButton", "label": "Open"})
        if not prompts or len(buttons) != 1:
            return False
        x, y = element_midpoint(buttons[0].node, tree)
        self.log(
            f"TAP Open on system prompt {prompts[0].node.get('label')!r} "
            f"at ({x:.2f}, {y:.2f})"
        )
        self.open_confirmation_deadline = 0.0
        self.send_tap(tree, x, y)
        return True

    def send_tap(self, tree: Mapping[str, Any], x: float, y: float) -> None:
        device_x, device_y = framebuffer_point(tree, self.interface_rotation, x, y)
        width, height = framebuffer_size(tree, self.interface_rotation)
        self.command([
            self.baguette,
            "tap",
            "--udid",
            self.udid,
            "--x",
            f"{device_x:.3f}",
            "--y",
            f"{device_y:.3f}",
            "--width",
            f"{width:.3f}",
            "--height",
            f"{height:.3f}",
        ])

    def send_swipe(
        self,
        tree: Mapping[str, Any],
        points: tuple[float, float, float, float],
    ) -> None:
        start_x, start_y, end_x, end_y = points
        device_start_x, device_start_y = framebuffer_point(
            tree, self.interface_rotation, start_x, start_y
        )
        device_end_x, device_end_y = framebuffer_point(
            tree, self.interface_rotation, end_x, end_y
        )
        width, height = framebuffer_size(tree, self.interface_rotation)
        self.command([
            self.baguette,
            "swipe",
            "--udid",
            self.udid,
            "--start-x",
            f"{device_start_x:.3f}",
            "--start-y",
            f"{device_start_y:.3f}",
            "--end-x",
            f"{device_end_x:.3f}",
            "--end-y",
            f"{device_end_y:.3f}",
            "--width",
            f"{width:.3f}",
            "--height",
            f"{height:.3f}",
            "--duration",
            "0.75",
        ])

    def wait_until(
        self,
        description: str,
        predicate: Callable[[Mapping[str, Any]], tuple[bool, str]],
        *,
        timeout: float | None = None,
    ) -> Mapping[str, Any]:
        deadline = time.monotonic() + (timeout if timeout is not None else self.timeout)
        last_detail = ""
        while time.monotonic() < deadline:
            try:
                tree = self.describe_tree()
                passed, last_detail = predicate(tree)
                if passed:
                    self.log(f"PASS {description}")
                    return tree
            except ScenarioFailure as error:
                last_detail = str(error)
            time.sleep(POLL_INTERVAL)
        suffix = f": {last_detail}" if last_detail else ""
        raise ScenarioFailure(f"Timed out waiting for {description}{suffix}")

    def wait_for_application(self) -> Mapping[str, Any]:
        def ready(tree: Mapping[str, Any]) -> tuple[bool, str]:
            label = str(tree.get("label") or "").lower()
            children = tree.get("children")
            passed = label == "vivobody" and isinstance(children, list) and bool(children)
            return passed, f"root label={label!r}, children={len(children) if isinstance(children, list) else 0}"

        return self.wait_until("the Vivobody accessibility tree", ready)

    def wait_for_selector(
        self,
        selector: Mapping[str, Any],
        *,
        unique: bool = False,
    ) -> tuple[Mapping[str, Any], list[Match]]:
        validate_selector(selector)
        found: list[Match] = []

        def present(tree: Mapping[str, Any]) -> tuple[bool, str]:
            nonlocal found
            found = find_matches(tree, selector)
            expected = len(found) == 1 if unique else bool(found)
            return expected, f"matched {len(found)} element(s)"

        tree = self.wait_until(f"selector {json.dumps(selector, sort_keys=True)}", present)
        return tree, found

    def wait_for_stable_selector(
        self,
        selector: Mapping[str, Any],
    ) -> tuple[Mapping[str, Any], Match]:
        validate_selector(selector)
        deadline = time.monotonic() + self.timeout
        previous_frame: tuple[float, float, float, float] | None = None
        stable_samples = 0
        last_detail = ""
        while time.monotonic() < deadline:
            try:
                tree = self.describe_tree()
                matches = find_matches(tree, selector)
                if len(matches) != 1:
                    previous_frame = None
                    stable_samples = 0
                    last_detail = f"matched {len(matches)} element(s)"
                else:
                    match = matches[0]
                    frame = visible_intersection(match.node, tree)
                    if frame is None:
                        previous_frame = None
                        stable_samples = 0
                        last_detail = "match had no visible frame"
                    elif previous_frame is not None and all(
                        abs(current - previous) <= 1.0
                        for current, previous in zip(frame, previous_frame)
                    ):
                        stable_samples += 1
                        if stable_samples >= 2:
                            self.log(
                                "PASS stable selector "
                                f"{json.dumps(selector, sort_keys=True)} at frame={frame}"
                            )
                            return tree, match
                    else:
                        stable_samples = 0
                    previous_frame = frame
                    last_detail = f"last frame={frame}, stable samples={stable_samples}"
            except ScenarioFailure as error:
                last_detail = str(error)
            time.sleep(POLL_INTERVAL)
        raise ScenarioFailure(
            f"Timed out waiting for stable selector {json.dumps(selector, sort_keys=True)}: "
            f"{last_detail}"
        )

    def wait_for_constraints(
        self,
        required: Sequence[Mapping[str, Any]],
        forbidden: Sequence[Mapping[str, Any]],
    ) -> Mapping[str, Any]:
        for selector in [*required, *forbidden]:
            validate_selector(selector)

        def satisfied(tree: Mapping[str, Any]) -> tuple[bool, str]:
            failures = constraint_failures(tree, required, forbidden)
            return not failures, "; ".join(failures)

        return self.wait_until("semantic assertions", satisfied)

    def wait_for_log_constraints(
        self,
        required: Sequence[str],
        forbidden: Sequence[str],
    ) -> None:
        deadline = time.monotonic() + self.timeout
        last_failures: list[str] = []
        while time.monotonic() < deadline:
            try:
                source = self.runtime_path.read_text(encoding="utf-8")
            except OSError as error:
                last_failures = [f"runtime log unavailable: {error}"]
                time.sleep(POLL_INTERVAL)
                continue
            last_failures = log_constraint_failures(source, required, forbidden)
            forbidden_failure = next(
                (failure for failure in last_failures if failure.startswith("found forbidden")),
                None,
            )
            if forbidden_failure is not None:
                raise ScenarioFailure(forbidden_failure)
            if not last_failures:
                self.log("PASS runtime log assertions")
                return
            time.sleep(POLL_INTERVAL)
        detail = "; ".join(last_failures) or "no matching runtime events"
        raise ScenarioFailure(f"Timed out waiting for runtime log assertions: {detail}")

    def tap(
        self,
        selector: Mapping[str, Any],
        x_fraction: float = 0.5,
        y_fraction: float = 0.5,
    ) -> None:
        tree, match = self.wait_for_stable_selector(selector)
        if match.node.get("enabled") is False:
            raise ScenarioFailure(f"Matched element is disabled: {describe_node(match)}")
        x, y = element_point(match.node, tree, x_fraction, y_fraction)
        self.log(f"TAP {describe_node(match)} at ({x:.2f}, {y:.2f})")
        self.send_tap(tree, x, y)

    def relaunch_tap(self, configuration: Mapping[str, Any]) -> None:
        selector = configuration["selector"]
        delay = float(configuration["delaySeconds"])
        tree, match = self.wait_for_stable_selector(selector)
        if match.node.get("enabled") is False:
            raise ScenarioFailure(f"Matched element is disabled: {describe_node(match)}")
        x, y = element_midpoint(match.node, tree)
        launch = self.scenario.get("launch", {})
        if not isinstance(launch, Mapping):
            raise ScenarioFailure("Scenario launch must be an object.")
        arguments = self.launch_arguments(launch)
        self.command(
            ["xcrun", "simctl", "terminate", self.udid, self.bundle_id],
            check=False,
        )
        if launch.get("resetPermissions", False):
            self.command([
                "xcrun", "simctl", "privacy", self.udid,
                "reset", "all", self.bundle_id,
            ])
        self.command(
            ["xcrun", "simctl", "launch", self.udid, self.bundle_id, *arguments]
        )
        launch_completed_at = time.monotonic()
        time.sleep(delay)
        elapsed = time.monotonic() - launch_completed_at
        self.log(
            f"RELAUNCH TAP {describe_node(match)} at ({x:.2f}, {y:.2f}) "
            f"{elapsed:.3f}s after launch returned"
        )
        self.send_tap(tree, x, y)

    def tap_at(self, configuration: Mapping[str, Any]) -> None:
        tree = self.describe_tree()
        root_frame = node_frame(tree)
        if root_frame is None:
            raise ScenarioFailure("Application accessibility root has no usable frame.")
        root_x, root_y, width, height = root_frame
        x_fraction = configuration["xFraction"]
        y_fraction = configuration["yFraction"]
        x = root_x + width * x_fraction
        y = root_y + height * y_fraction
        self.log(
            f"TAP normalized point ({x_fraction:.3f}, {y_fraction:.3f}) "
            f"at ({x:.2f}, {y:.2f})"
        )
        self.send_tap(tree, x, y)

    def scroll_to(self, configuration: Mapping[str, Any]) -> None:
        selector = configuration.get("selector")
        if not isinstance(selector, Mapping):
            raise ScenarioFailure("scrollTo.selector must be a selector object.")
        validate_selector(selector)
        direction = configuration.get("direction", "up")
        if not isinstance(direction, str):
            raise ScenarioFailure("scrollTo.direction must be a string.")
        max_swipes = configuration.get("maxSwipes", 6)
        if not isinstance(max_swipes, int) or isinstance(max_swipes, bool) or max_swipes < 1:
            raise ScenarioFailure("scrollTo.maxSwipes must be a positive integer.")
        lane = _optional_lane(configuration, "scrollTo")

        for attempt in range(max_swipes + 1):
            tree = self.describe_tree()
            matches = find_matches(tree, selector)
            if matches:
                self.log(
                    f"PASS scrolled to {json.dumps(selector, sort_keys=True)} "
                    f"after {attempt} swipe(s)"
                )
                return
            if attempt == max_swipes:
                break
            points = swipe_points(tree, direction, swipe_lane(tree, lane, direction))
            self.log(
                f"SWIPE {direction} toward {json.dumps(selector, sort_keys=True)} "
                f"({attempt + 1}/{max_swipes})"
            )
            self.send_swipe(tree, points)
            time.sleep(POLL_INTERVAL)
        raise ScenarioFailure(
            f"Could not scroll {direction} to selector "
            f"{json.dumps(selector, sort_keys=True)} after {max_swipes} swipe(s)."
        )

    def swipe(self, configuration: Mapping[str, Any]) -> None:
        direction = configuration.get("direction", "up")
        if direction not in SWIPE_DIRECTIONS:
            raise ScenarioFailure("swipe.direction must be 'up', 'down', 'left', or 'right'.")
        count = configuration.get("count", 1)
        if not isinstance(count, int) or isinstance(count, bool) or count < 1:
            raise ScenarioFailure("swipe.count must be a positive integer.")
        lane = _optional_lane(configuration, "swipe")

        for iteration in range(count):
            tree = self.describe_tree()
            points = swipe_points(tree, direction, swipe_lane(tree, lane, direction))
            self.log(f"SWIPE {direction} ({iteration + 1}/{count})")
            self.send_swipe(tree, points)
            time.sleep(POLL_INTERVAL)

    def type_text(self, value: str) -> None:
        self.log(f"TYPE {value!r}")
        self.command([
            self.baguette,
            "type",
            "--udid",
            self.udid,
            "--text",
            value,
        ])

    def run_step(self, index: int, step: Mapping[str, Any]) -> None:
        if len(step) != 1:
            raise ScenarioFailure(f"Step {index} must contain exactly one action.")
        action, payload = next(iter(step.items()))
        self.log(f"STEP {index} {action}")
        if action == "wait":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} wait payload must be a selector object.")
            self.wait_for_selector(payload)
        elif action == "waitAbsent":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} waitAbsent payload must be a selector object.")
            self.wait_for_constraints([], [payload])
        elif action == "tap":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} tap payload must be a selector object.")
            self.tap(payload)
        elif action == "tapIn":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} tapIn payload must be an object.")
            self.tap(payload["selector"], payload["xFraction"], payload["yFraction"])
        elif action == "pinch":
            tree, match = self.wait_for_stable_selector(payload["selector"])
            point = element_point(match.node, tree, payload["xFraction"], payload["yFraction"])
            x, y = framebuffer_point(tree, self.interface_rotation, *point)
            width, height = framebuffer_size(tree, self.interface_rotation)
            self.command([
                self.baguette, "pinch", "--udid", self.udid,
                "--cx", str(x), "--cy", str(y),
                "--start-spread", str(payload["startSpread"]),
                "--end-spread", str(payload["endSpread"]),
                "--width", str(width), "--height", str(height),
            ])
        elif action == "relaunchTap":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(
                    f"Step {index} relaunchTap payload must be an object."
                )
            self.relaunch_tap(payload)
        elif action == "tapAt":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} tapAt payload must be an object.")
            self.tap_at(payload)
        elif action == "scrollTo":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} scrollTo payload must be an object.")
            self.scroll_to(payload)
        elif action == "swipe":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} swipe payload must be an object.")
            self.swipe(payload)
        elif action == "typeText":
            if not isinstance(payload, str) or not payload:
                raise ScenarioFailure(
                    f"Step {index} typeText payload must be a non-empty string."
                )
            self.type_text(payload)
        elif action == "assert":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} assert payload must be an object.")
            self.wait_for_constraints(
                _selector_list(payload.get("required", []), f"step {index} required"),
                _selector_list(payload.get("forbidden", []), f"step {index} forbidden"),
            )
        elif action == "relaunch":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} relaunch payload must be an object.")
            self.launch(payload)
        elif action == "openURL":
            if not isinstance(payload, str):
                raise ScenarioFailure(f"Step {index} openURL payload must be a string.")
            self.command(["xcrun", "simctl", "openurl", self.udid, payload])
            self.open_confirmation_deadline = time.monotonic() + self.timeout
        else:
            raise ScenarioFailure(f"Step {index} uses unsupported action {action!r}.")

    def capture_artifacts(self, stem: str) -> None:
        screenshot = self.output_dir / f"{stem}.jpg"
        ui_tree = self.output_dir / f"{stem}-ui.json"
        try:
            self.command([
                self.baguette,
                "screenshot",
                "--udid",
                self.udid,
                "--output",
                str(screenshot),
            ])
        except ScenarioFailure as error:
            self.log(f"CAPTURE WARNING {error}")
        try:
            self.describe_tree(ui_tree)
            self.log(f"UI TREE {ui_tree}")
        except ScenarioFailure as error:
            self.log(f"CAPTURE WARNING {error}")

    def run(self) -> int:
        self.output_dir.mkdir(parents=True, exist_ok=True)
        self.actions_path.write_text("", encoding="utf-8")
        status = "failed"
        error_message: str | None = None
        capture_stem = "failure"
        try:
            self.start_runtime_log()
            launch = self.scenario.get("launch", {})
            if not isinstance(launch, Mapping):
                raise ScenarioFailure("Scenario launch must be an object.")
            if self.interface_rotation is not None:
                self.open_hinge()
            self.launch(launch)

            steps = self.scenario.get("steps", [])
            if not isinstance(steps, list):
                raise ScenarioFailure("Scenario steps must be an array.")
            for index, step in enumerate(steps, start=1):
                if not isinstance(step, Mapping):
                    raise ScenarioFailure(f"Step {index} must be an object.")
                self.run_step(index, step)

            required = _selector_list(self.scenario.get("required", []), "required")
            forbidden = _selector_list(self.scenario.get("forbidden", []), "forbidden")
            self.wait_for_constraints(required, forbidden)
            required_logs = _string_list(
                self.scenario.get("requiredLogs", []),
                "requiredLogs",
            )
            forbidden_logs = _string_list(
                self.scenario.get("forbiddenLogs", []),
                "forbiddenLogs",
            )
            if required_logs or forbidden_logs:
                self.wait_for_log_constraints(required_logs, forbidden_logs)
            status = "passed"
            capture_stem = "final"
            self.log("SCENARIO PASSED")
        except (ScenarioFailure, OSError) as error:
            error_message = str(error)
            self.log(f"SCENARIO FAILED {error_message}")
        finally:
            self.capture_artifacts(capture_stem)
            self.stop_runtime_log()
            finished_at = datetime.now(timezone.utc)
            result = {
                "scenario": self.scenario.get("name"),
                "status": status,
                "error": error_message,
                "startedAt": self.started_at.isoformat(),
                "finishedAt": finished_at.isoformat(),
                "durationSeconds": round((finished_at - self.started_at).total_seconds(), 3),
                "artifacts": {
                    "screenshot": f"{capture_stem}.jpg",
                    "uiTree": f"{capture_stem}-ui.json",
                    "actions": self.actions_path.name,
                    "runtime": self.runtime_path.name,
                },
            }
            (self.output_dir / "result.json").write_text(
                json.dumps(result, indent=2, sort_keys=True) + "\n",
                encoding="utf-8",
            )

        if self.quiet:
            name = self.scenario.get("name")
            duration = result["durationSeconds"]
            if status == "passed":
                print(f"PASS  {name}  {duration:.1f}s", flush=True)
            else:
                print(f"FAIL  {name}  {duration:.1f}s", flush=True)
                print(f"      {error_message}", flush=True)
                print(
                    f"      evidence: {self.output_dir}/ "
                    "(failure.jpg, failure-ui.json, actions.log, runtime.log)",
                    flush=True,
                )
            return 0 if status == "passed" else 1

        print(flush=True)
        print(f"Scenario:   {self.scenario.get('name')}", flush=True)
        print(f"Status:     {status}", flush=True)
        print(f"Artifacts:  {self.output_dir}", flush=True)
        if error_message:
            print(f"Error:      {error_message}", file=sys.stderr, flush=True)
        return 0 if status == "passed" else 1


def _optional_lane(payload: Mapping[str, Any], action: str) -> Mapping[str, Any] | None:
    lane = payload.get("lane")
    if lane is None:
        return None
    if not isinstance(lane, Mapping):
        raise ScenarioFailure(f"{action}.lane must be a selector object.")
    validate_selector(lane)
    return lane


def _selector_list(value: Any, field: str) -> list[Mapping[str, Any]]:
    if not isinstance(value, list) or not all(isinstance(item, Mapping) for item in value):
        raise ScenarioFailure(f"Scenario {field} must be an array of selector objects.")
    return list(value)


def _string_list(value: Any, field: str) -> list[str]:
    if not isinstance(value, list) or not all(
        isinstance(item, str) and item
        for item in value
    ):
        raise ScenarioFailure(f"Scenario {field} must be an array of non-empty strings.")
    return list(value)


def validate_launch_configuration(configuration: Any, field: str) -> None:
    if not isinstance(configuration, Mapping):
        raise ScenarioFailure(f"Scenario {field} must be an object.")
    unknown = set(configuration) - {"reset", "resetPermissions", "tab", "arguments"}
    if unknown:
        raise ScenarioFailure(
            f"Scenario {field} has unsupported field(s): {', '.join(sorted(unknown))}."
        )
    if "reset" in configuration and not isinstance(configuration["reset"], bool):
        raise ScenarioFailure(f"Scenario {field}.reset must be a boolean.")
    if "resetPermissions" in configuration and not isinstance(
        configuration["resetPermissions"], bool
    ):
        raise ScenarioFailure(f"Scenario {field}.resetPermissions must be a boolean.")
    tab = configuration.get("tab")
    if tab is not None and tab not in {"today", "history", "library", "insights", "me"}:
        raise ScenarioFailure(f"Scenario {field}.tab has unknown value {tab!r}.")
    arguments = configuration.get("arguments", [])
    if not isinstance(arguments, list) or not all(isinstance(value, str) for value in arguments):
        raise ScenarioFailure(f"Scenario {field}.arguments must be an array of strings.")


def _validate_fraction_payload(
    index: int,
    action: str,
    payload: Any,
    allowed: set[str],
) -> None:
    if not isinstance(payload, Mapping):
        raise ScenarioFailure(f"Step {index} {action} payload must be an object.")
    unknown = set(payload) - allowed
    if unknown:
        raise ScenarioFailure(
            f"Step {index} {action} has unsupported field(s): {', '.join(sorted(unknown))}."
        )
    for field in ("xFraction", "yFraction"):
        value = payload.get(field)
        if (
            not isinstance(value, (int, float))
            or isinstance(value, bool)
            or not 0 <= value <= 1
        ):
            raise ScenarioFailure(
                f"Step {index} {action}.{field} must be a number from 0 through 1."
            )


def validate_scenario_definition(scenario: Mapping[str, Any]) -> None:
    unknown = set(scenario) - {
        "name",
        "launch",
        "steps",
        "required",
        "forbidden",
        "requiredLogs",
        "forbiddenLogs",
        "interfaceRotation",
    }
    if unknown:
        raise ScenarioFailure(
            f"Scenario has unsupported top-level field(s): {', '.join(sorted(unknown))}."
        )
    rotation = scenario.get("interfaceRotation")
    if rotation is not None and rotation not in INTERFACE_ROTATIONS:
        raise ScenarioFailure(
            f"Scenario interfaceRotation must be one of: {', '.join(INTERFACE_ROTATIONS)}."
        )
    validate_launch_configuration(scenario.get("launch", {}), "launch")
    required = _selector_list(scenario.get("required", []), "required")
    forbidden = _selector_list(scenario.get("forbidden", []), "forbidden")
    _string_list(scenario.get("requiredLogs", []), "requiredLogs")
    _string_list(scenario.get("forbiddenLogs", []), "forbiddenLogs")
    for selector in [*required, *forbidden]:
        validate_selector(selector)

    steps = scenario.get("steps", [])
    if not isinstance(steps, list):
        raise ScenarioFailure("Scenario steps must be an array.")
    for index, step in enumerate(steps, start=1):
        if not isinstance(step, Mapping) or len(step) != 1:
            raise ScenarioFailure(f"Step {index} must contain exactly one action.")
        action, payload = next(iter(step.items()))
        if action in {"wait", "waitAbsent", "tap"}:
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} {action} payload must be a selector object.")
            validate_selector(payload)
        elif action == "relaunchTap":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} relaunchTap payload must be an object.")
            unknown_relaunch_tap = set(payload) - {"selector", "delaySeconds"}
            if unknown_relaunch_tap:
                raise ScenarioFailure(
                    f"Step {index} relaunchTap has unsupported field(s): "
                    f"{', '.join(sorted(unknown_relaunch_tap))}."
                )
            selector = payload.get("selector")
            if not isinstance(selector, Mapping):
                raise ScenarioFailure(
                    f"Step {index} relaunchTap.selector must be an object."
                )
            validate_selector(selector)
            delay = payload.get("delaySeconds")
            if (
                not isinstance(delay, (int, float))
                or isinstance(delay, bool)
                or not 0 <= delay <= 5
            ):
                raise ScenarioFailure(
                    f"Step {index} relaunchTap.delaySeconds must be a number from 0 through 5."
                )
        elif action == "tapAt":
            _validate_fraction_payload(index, action, payload, {"xFraction", "yFraction"})
        elif action in {"tapIn", "pinch"}:
            spreads = {"startSpread", "endSpread"} if action == "pinch" else set()
            _validate_fraction_payload(index, action, payload, {"selector", "xFraction", "yFraction"} | spreads)
            for field in spreads:
                value = payload.get(field)
                if type(value) not in (int, float) or value <= 0:
                    raise ScenarioFailure(f"Step {index} pinch.{field} must be positive.")
            selector = payload.get("selector")
            if not isinstance(selector, Mapping):
                raise ScenarioFailure(f"Step {index} {action}.selector must be an object.")
            validate_selector(selector)
        elif action == "assert":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} assert payload must be an object.")
            assert_required = _selector_list(payload.get("required", []), f"step {index} required")
            assert_forbidden = _selector_list(payload.get("forbidden", []), f"step {index} forbidden")
            for selector in [*assert_required, *assert_forbidden]:
                validate_selector(selector)
        elif action == "relaunch":
            validate_launch_configuration(payload, f"step {index} relaunch")
        elif action == "openURL":
            if not isinstance(payload, str) or not payload:
                raise ScenarioFailure(f"Step {index} openURL payload must be a non-empty string.")
        elif action == "scrollTo":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} scrollTo payload must be an object.")
            unknown_scroll = set(payload) - {"selector", "direction", "maxSwipes", "lane"}
            if unknown_scroll:
                raise ScenarioFailure(
                    f"Step {index} scrollTo has unsupported field(s): "
                    f"{', '.join(sorted(unknown_scroll))}."
                )
            selector = payload.get("selector")
            if not isinstance(selector, Mapping):
                raise ScenarioFailure(f"Step {index} scrollTo.selector must be an object.")
            validate_selector(selector)
            if payload.get("direction", "up") not in SWIPE_DIRECTIONS:
                raise ScenarioFailure(
                    f"Step {index} scrollTo.direction must be 'up', 'down', 'left', or 'right'."
                )
            if payload.get("direction") in HORIZONTAL_SWIPE_DIRECTIONS and "lane" not in payload:
                raise ScenarioFailure(f"Step {index} scrollTo left or right needs a lane.")
            max_swipes = payload.get("maxSwipes", 6)
            if not isinstance(max_swipes, int) or isinstance(max_swipes, bool) or max_swipes < 1:
                raise ScenarioFailure(f"Step {index} scrollTo.maxSwipes must be a positive integer.")
            _optional_lane(payload, f"Step {index} scrollTo")
        elif action == "swipe":
            if not isinstance(payload, Mapping):
                raise ScenarioFailure(f"Step {index} swipe payload must be an object.")
            unknown_swipe = set(payload) - {"direction", "count", "lane"}
            if unknown_swipe:
                raise ScenarioFailure(
                    f"Step {index} swipe has unsupported field(s): "
                    f"{', '.join(sorted(unknown_swipe))}."
                )
            if payload.get("direction", "up") not in SWIPE_DIRECTIONS:
                raise ScenarioFailure(
                    f"Step {index} swipe.direction must be 'up', 'down', 'left', or 'right'."
                )
            if payload.get("direction") in HORIZONTAL_SWIPE_DIRECTIONS and "lane" not in payload:
                raise ScenarioFailure(f"Step {index} swipe left or right needs a lane.")
            swipe_count = payload.get("count", 1)
            if not isinstance(swipe_count, int) or isinstance(swipe_count, bool) or swipe_count < 1:
                raise ScenarioFailure(f"Step {index} swipe.count must be a positive integer.")
            _optional_lane(payload, f"Step {index} swipe")
        elif action == "typeText":
            if not isinstance(payload, str) or not payload:
                raise ScenarioFailure(
                    f"Step {index} typeText payload must be a non-empty string."
                )
            if not payload.isascii():
                raise ScenarioFailure(
                    f"Step {index} typeText payload must contain US-ASCII text."
                )
        else:
            raise ScenarioFailure(f"Step {index} uses unsupported action {action!r}.")


def load_scenario(name: str, directory: Path) -> Mapping[str, Any]:
    if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", name):
        raise ScenarioFailure(
            "Scenario names may contain lowercase letters, numbers, and single hyphens."
        )
    path = directory / f"{name}.json"
    if not path.is_file():
        available = ", ".join(sorted(item.stem for item in directory.glob("*.json")))
        suffix = f" Available scenarios: {available}." if available else ""
        raise ScenarioFailure(f"Unknown scenario {name!r}.{suffix}")
    try:
        scenario = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise ScenarioFailure(f"Could not load scenario {path}: {error}") from error
    if not isinstance(scenario, Mapping):
        raise ScenarioFailure(f"Scenario {path} must contain a JSON object.")
    if scenario.get("name") != name:
        raise ScenarioFailure(
            f"Scenario file {path.name} must declare name {name!r}, got {scenario.get('name')!r}."
        )
    validate_scenario_definition(scenario)
    return scenario


def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Run a semantic Baguette verification scenario."
    )
    parser.add_argument("--scenario", required=True)
    parser.add_argument("--udid", required=True)
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--scenarios-dir", type=Path, default=DEFAULT_SCENARIOS_DIR)
    parser.add_argument("--baguette", default="baguette")
    parser.add_argument("--timeout", type=float, default=DEFAULT_TIMEOUT)
    parser.add_argument(
        "--quiet",
        action="store_true",
        help="Print one result line; the action trace still goes to actions.log.",
    )
    return parser.parse_args(argv)


def main(argv: Sequence[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        scenario = load_scenario(args.scenario, args.scenarios_dir)
    except ScenarioFailure as error:
        print(f"error: {error}", file=sys.stderr)
        return 2
    runner = ScenarioRunner(
        scenario=scenario,
        udid=args.udid,
        bundle_id=args.bundle_id,
        output_dir=args.output_dir,
        baguette=args.baguette,
        timeout=args.timeout,
        quiet=args.quiet,
    )
    return runner.run()


if __name__ == "__main__":
    raise SystemExit(main())
