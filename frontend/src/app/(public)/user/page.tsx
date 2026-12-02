"use client";

import { LogIn } from "lucide-react";
import { notFound, useSearchParams } from "next/navigation";
import { Suspense } from "react";

import { VSekaiMark } from "~/components/vsekai-mark";
import { Button } from "~/components/button";
import { useOptionalSession } from "~/hooks/session";
import { Banner } from "~/components/banner";
import { useReturnIntent } from "~/hooks/return-intent";

import { useUser } from "./data";
import { UserProfile } from "./profile";

// Static export has no [userId] route segment: the profile key (username or id) comes from ?u=,
// defaulting to the signed-in user. useSearchParams needs a Suspense boundary under output: export.
function UserPageInner() {
	const { withReturnIntent } = useReturnIntent();
	const session = useOptionalSession();

	const userId = useSearchParams().get("u") ?? "me";

	const user = useUser(userId);
	if (!user) return notFound();

	return (
		<>
			{!session && (
				<Banner
					actions={
						<>
							<Button href={withReturnIntent("/login")} type="ghost">
								Sign In <LogIn className="size-4" />
							</Button>
							<Button href={withReturnIntent("/sign-up")}>
								Create an Account
							</Button>
						</>
					}
				>
					<VSekaiMark className="inline size-4" /> V-Sekai, a completely free
					and open source social VR platform.
				</Banner>
			)}
			<UserProfile userId={userId} />
		</>
	);
}

export default function UserPage() {
	return (
		<Suspense>
			<UserPageInner />
		</Suspense>
	);
}
