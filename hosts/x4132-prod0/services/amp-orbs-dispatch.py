# Runs Amp orbs on Daytona. Amp's side of the contract:
# https://ampcode.com/docs/orbs/self-hosted#dispatch-contract
import hashlib
import os
import time

from daytona import Daytona
from daytona.v2 import (
    DISABLED, DaytonaError, ImageNameTakenError, NotFoundError, Resources,
)

orb_id = os.environ["ORB_ID"]
operation = os.environ["ORB_OPERATION"]
snapshot_id = os.environ.get("ORB_SNAPSHOT_ID")
# Daytona reserves names that start with "snap-", so hash Amp's ID.
snapshot_name = snapshot_id and (
    "amp-snapshot-" + hashlib.sha256(snapshot_id.encode()).hexdigest()[:32]
)

# Amp allows five minutes per job, or ten for a pause that saves a snapshot.
deadline = time.monotonic() + (570 if operation == "pause" and snapshot_id else 280)


def left(reserve=0):
    return max(1, int(deadline - time.monotonic() - reserve))


def find(client):
    for sandbox in client.find_by_name(orb_id):
        # Search results can lag, so read the current state.
        try:
            sandbox.refresh_data()
        except NotFoundError:
            continue
        if sandbox.state in ("queued", "creating", "starting"):
            sandbox.wait(until="started", timeout=left())
        elif sandbox.state == "pausing":
            # A pause that fails goes back to started.
            sandbox.wait(until=["paused", "started"], timeout=left())
        elif sandbox.state == "stopping":
            sandbox.wait(until="stopped", timeout=left())
        if sandbox.state not in ("destroying", "destroyed"):
            return sandbox
    return None


def base_prefix():
    source = os.environ["ORB_IMAGE"]
    return f"amp-orb-{hashlib.sha256(source.encode()).hexdigest()[:8]}-"


def base_images(client):
    """Ready copies of ORB_IMAGE, newest first."""
    images = [
        image for image in client.images.iter()
        if (image.name or "").startswith(base_prefix()) and image.status == "ready"
    ]
    return sorted(images, key=lambda image: image.created_at, reverse=True)


def delete_old_images(client):
    # Daytona refuses to delete an image that a sandbox still uses.
    for image in base_images(client)[1:]:
        try:
            client.images.delete(image.id)
        except DaytonaError as error:
            print(f"kept old image {image.name}: {error}")


def boot_image(client):
    if snapshot_name:
        try:
            image = client.images.get(snapshot_name)
            if image.status == "ready":
                return image.id
        except NotFoundError:
            pass
    source = os.environ["ORB_IMAGE"]
    # Pulling an existing name returns that image, so a name that changes weekly
    # refreshes the image weekly. Amp updates its tag many times a day.
    name = f"{base_prefix()}{int(time.time() // (7 * 86400))}"
    image = client.images.pull(source, name=name, wait=False)
    if image.status == "ready":
        return image.id
    ready = base_images(client)
    if ready:
        # Use the previous image while Daytona pulls the new one.
        return ready[0].id
    return client.images.pull(source, name=name, timeout=left()).id


def spawn(client):
    sandbox = find(client)
    created = False
    if sandbox and sandbox.state == "error":
        # Daytona only accepts a delete here; Amp sets up the new orb again.
        sandbox.delete(timeout=left())
        sandbox = None
    if sandbox is None:
        sandbox = client.create(
            boot_image(client),
            name=orb_id,
            user="user",
            persistent=True,
            # 1 core is 2 vCPUs. Billing follows usage above the guarantee.
            resources=Resources(
                cpu=0.5, cpu_max=2,
                memory_mib=2048, memory_max_mib=8192,
                disk_max_mib=40960,
            ),
            # The default pauses a sandbox after five minutes, even a busy one.
            # A day is the maximum, and it restarts on every resume.
            lifecycle_policy={
                "timeout_seconds": 86400,
                "on_timeout": "pause",
                "idle_expiry_seconds": DISABLED,
            },
            wait_seconds=left(),
        )
        if sandbox.state != "started":
            sandbox.wait(timeout=left())
        created = True
    elif sandbox.state == "paused":
        sandbox.resume(timeout=left())
    elif sandbox.state == "stopped":
        sandbox.start(timeout=left())

    env = {k: os.environ[k] for k in ("ORB_TOKEN", "AMP_URL") if k in os.environ}
    sandbox.process.start(
        argv=["bash", "-lc", "cd && exec amp orb bootstrap"], user="user", env=env
    )
    if created:
        delete_old_images(client)


def capture(client, sandbox):
    sandbox.exec("sync", timeout=30)
    try:
        image = sandbox.capture_image(name=snapshot_name)
    except ImageNameTakenError:
        return
    # Leave time for the pause itself.
    image = client.images.get(image.id, wait="ready", timeout=left(reserve=120))
    if image.status != "ready":
        raise RuntimeError(f"snapshot {snapshot_id} {image.status}: {image.error}")


def pause(client):
    sandbox = find(client)
    if sandbox is None or sandbox.state != "started":
        return
    try:
        if snapshot_name:
            capture(client, sandbox)
    finally:
        sandbox.pause(timeout=left())


def delete(client):
    for sandbox in client.find_by_name(orb_id):
        try:
            sandbox.delete(timeout=left())
        except NotFoundError:
            pass


with Daytona() as daytona:
    {"spawn": spawn, "pause": pause, "delete": delete}[operation](daytona.v2)
