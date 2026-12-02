import { Suspense } from "react";

import { LoginForm } from "./form";
import { OAuth2StateRestore } from "./oauth2-state-restore";

export default function LoginPage() {
	return (
		<div className="flex h-full grow items-center justify-center">
			<Suspense>
				<OAuth2StateRestore />
				<LoginForm />
			</Suspense>
		</div>
	);
}
